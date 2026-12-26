#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = [
#     "markdown-it-py>=3.0,<5.0",
#     "pyyaml>=6.0,<7.0",
#     "tiktoken>=0.8,<1.0",
# ]
# ///
"""Deterministic syntactic, structural, drift, and safety checker for Rigix Markdown docs.

Run against the whole repo (tracked `.md` files, excluding `docs/research/*` by default):
    uv run --script scripts/check-docs.py

Run against specific paths during edit/review loops:
    uv run --script scripts/check-docs.py AGENTS.md .agent/skills/validate-docs/SKILL.md

Include `docs/research/*` (exempt from the 24,000 B byte cap; adds citation-date & peer-parity checks):
    uv run --script scripts/check-docs.py --include-research

Also verify external URL liveness (cached HEAD/GET, opt-in network):
    uv run --script scripts/check-docs.py --check-urls

Run built-in rule fixtures:
    uv run --script scripts/check-docs.py --self-test

Exit codes:
    0  No FAIL violations (advisory WARN messages allowed)
    1  One or more FAIL violations (or self-test failure)
    2  Usage error, missing path, or git discovery failure
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
from collections import defaultdict
from dataclasses import dataclass
from pathlib import Path
from typing import Sequence
from urllib.parse import unquote, urlsplit

import tiktoken
import yaml
from markdown_it import MarkdownIt
from markdown_it.token import Token

MAX_DOC_BYTES = 24_000
MAX_SKILL_LINES = 500
MAX_SKILL_TOKENS_WARN = 5_000
MAX_AGGREGATE_RULES_TOKENS_WARN = 20_000
MAX_DELTA_SKILL_BULLET_WORDS_WARN = 60
MIN_DUPLICATE_RULE_CHARS = 80
URL_TIMEOUT_SECONDS = 8

REQUIRED_SKILL_FRONTMATTER_KEYS = frozenset({"name", "description"})
REQUIRED_ADR_HEADINGS = ("Status", "Context")
REPO_PATH_PREFIXES = ("docs/", "scripts/", ".agent/", ".agents/", "server/", "ui/")
PLANNED_PATHS: dict[str, str] = {
    ".agents/rules": "planned Antigravity workspace rules directory",
    ".agents/skills": "planned Antigravity workspace skills directory",
    "ui/tauri": "deferred Tauri v3 desktop shell",
    "ui/web/src/components/charts": "ADR-0002 ECharts wrapper components",
}
# Intentionally standalone files allowed to share identical lines with each other.
# Duplication between one of these and any non-listed file still triggers a WARN.
STANDALONE_DUPLICATION_EXEMPT: frozenset[str] = frozenset({
    "docs/agents/hydrogen-deltas.md",
    "docs/agents/helium-deltas.md",
})

STALE_RUBRIC_RE = re.compile(r">= ?90|\b0[–-]10\b|\b([0-9]|10)/10\b")
LINE_ANCHOR_RE = re.compile(r"^L(\d+)(?:-L?(\d+))?$")
HEADING_PUNCT_RE = re.compile(r"[^\w\s-]", re.UNICODE)
WHITESPACE_RUN_RE = re.compile(r"\s+")
ISO_DATE_RE = re.compile(r"\b\d{4}-\d{2}-\d{2}\b")
LINE_SUFFIX_RE = re.compile(r":\d+(?:-\d+)?$")
DEV_SH_CMD_RE = re.compile(r"^\./dev\.sh\s+([a-z0-9_-]+)\b")
DEV_SH_CASE_RE = re.compile(r"^\s+([A-Za-z0-9_-]+(?:\|[A-Za-z0-9_-]+)*)\)\s*$")
PNPM_WEB_CMD_RE = re.compile(r"^pnpm\s+--filter\s+web\s+([a-z0-9:_-]+)\b")
SUBSECTION_NUM_RE = re.compile(r"^(\d+\.\d+)\b")
TIER_PREFIX_RE = re.compile(r"^(Tier\s+\d+)\b")
EXTERNAL_SCHEMES = frozenset({"http", "https", "mailto", "tel", "ftp", "data", "javascript"})

SECRET_PATTERNS: tuple[tuple[str, re.Pattern[str]], ...] = (
    ("private-key", re.compile(r"-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----")),
    ("api-key-sk", re.compile(r"\bsk-(?:proj-|ant-)?[A-Za-z0-9_-]{20,}\b")),
    ("github-token", re.compile(r"\bgh[pousr]_[A-Za-z0-9]{20,}\b")),
    ("google-api-key", re.compile(r"\bAIza[0-9A-Za-z_-]{30,}\b")),
    ("slack-token", re.compile(r"\bxox[baprs]-[A-Za-z0-9-]{20,}\b")),
    ("aws-access-key", re.compile(r"\bAKIA[0-9A-Z]{16}\b")),
    ("bearer-token", re.compile(r"\bBearer\s+[A-Za-z0-9._-]{24,}\b")),
)

_MD = MarkdownIt("commonmark")
_ENCODING: tiktoken.Encoding | None = None


@dataclass(frozen=True)
class Finding:
    level: str  # "FAIL" or "WARN"
    path: str
    line: int
    rule: str
    message: str

    def format(self) -> str:
        return f"{self.level} {self.path}:{self.line}: {self.rule}: {self.message}"


@dataclass(frozen=True)
class RepoContext:
    repo_root: Path
    dev_subcommands: frozenset[str]
    web_scripts: frozenset[str]
    check_urls: bool = False


def build_repo_context(repo_root: Path, check_urls: bool = False) -> RepoContext:
    dev_subcommands: set[str] = set()
    dev_sh = repo_root / "dev.sh"
    if dev_sh.is_file():
        try:
            for line in dev_sh.read_text(encoding="utf-8").splitlines():
                match = DEV_SH_CASE_RE.match(line)
                if match:
                    for label in match.group(1).split("|"):
                        if not label.startswith("-"):
                            dev_subcommands.add(label)
        except OSError:
            pass

    web_scripts: set[str] = set()
    pkg_json = repo_root / "ui" / "web" / "package.json"
    if pkg_json.is_file():
        try:
            data = json.loads(pkg_json.read_text(encoding="utf-8"))
            if isinstance(data, dict):
                scripts = data.get("scripts", {})
                if isinstance(scripts, dict):
                    web_scripts.update(str(k) for k in scripts.keys())
        except (OSError, json.JSONDecodeError):
            pass

    return RepoContext(
        repo_root=repo_root,
        dev_subcommands=frozenset(dev_subcommands),
        web_scripts=frozenset(web_scripts),
        check_urls=check_urls,
    )


def count_tokens(text: str) -> int:
    global _ENCODING
    if _ENCODING is None:
        _ENCODING = tiktoken.get_encoding("cl100k_base")
    return len(_ENCODING.encode(text, disallowed_special=()))


def slugify_heading(text: str) -> str:
    """Approximate GitHub-style heading anchor slugification."""
    slug = text.strip().lower()
    slug = HEADING_PUNCT_RE.sub("", slug)
    slug = WHITESPACE_RUN_RE.sub("-", slug)
    return slug


def split_frontmatter(text: str) -> tuple[str | None, str, int]:
    """Return (raw_yaml_or_none, body, body_start_line_1indexed)."""
    lines = text.splitlines(keepends=True)
    if not lines or lines[0].rstrip("\r\n") != "---":
        return None, text, 1
    for idx in range(1, len(lines)):
        if lines[idx].rstrip("\r\n") == "---":
            raw_yaml = "".join(lines[1:idx])
            body = "".join(lines[idx + 1 :])
            return raw_yaml, body, idx + 2
    return "".join(lines[1:]), "", len(lines) + 1


def has_unclosed_frontmatter(text: str) -> bool:
    lines = text.splitlines()
    if not lines or lines[0] != "---":
        return False
    return all(line != "---" for line in lines[1:])


def is_skill_doc(rel_path: str) -> bool:
    return Path(rel_path).name == "SKILL.md"


def is_rule_doc(rel_path: str) -> bool:
    parts = Path(rel_path).parts
    return len(parts) >= 3 and parts[0] == ".agents" and parts[1] == "rules" and rel_path.endswith(".md")


def is_aggregate_rules_doc(rel_path: str) -> bool:
    return rel_path in {"AGENTS.md", "CLAUDE.md"} or is_rule_doc(rel_path)


def is_research_doc(rel_path: str) -> bool:
    parts = Path(rel_path).parts
    return len(parts) >= 3 and parts[0] == "docs" and parts[1] == "research"


def is_adr_doc(rel_path: str) -> bool:
    parts = Path(rel_path).parts
    return len(parts) >= 3 and parts[0] == "docs" and parts[1] == "adr" and rel_path.endswith(".md")


def is_model_delta_doc(rel_path: str) -> bool:
    parts = Path(rel_path).parts
    name = Path(rel_path).name
    return (
        len(parts) >= 3
        and parts[0] == "docs"
        and parts[1] == "agents"
        and name.endswith("-deltas.md")
        and name != "code-review-deltas.md"
    )


def is_duplication_scope_doc(rel_path: str) -> bool:
    return rel_path.startswith("docs/agents/") or rel_path.startswith(".agent/skills/")


def display_path(path: Path, repo_root: Path) -> str:
    try:
        return path.resolve().relative_to(repo_root.resolve()).as_posix()
    except ValueError:
        return path.as_posix()


@dataclass
class ParsedMarkdown:
    links: list[tuple[str, int]]
    headings: list[tuple[int, str]]
    prose_lines: list[tuple[int, str]]
    code_spans: list[tuple[str, int]]
    fences: list[tuple[str, str, int]]  # (info, content, start_line)
    list_item_texts: list[tuple[int, str]]  # (start_line, text)


def parse_markdown_info(body: str, body_start_line: int) -> ParsedMarkdown:
    tokens = _MD.parse(body)
    links: list[tuple[str, int]] = []
    headings: list[tuple[int, str]] = []
    prose_lines: list[tuple[int, str]] = []
    code_spans: list[tuple[str, int]] = []
    fences: list[tuple[str, str, int]] = []
    list_item_texts: list[tuple[int, str]] = []

    i = 0
    while i < len(tokens):
        tok = tokens[i]
        base_line = (tok.map[0] + body_start_line) if tok.map else body_start_line

        if tok.type in {"fence", "code_block"}:
            fences.append((tok.info.strip().lower(), tok.content, base_line))

        elif tok.type == "heading_open":
            level = int(tok.tag[1]) if len(tok.tag) == 2 and tok.tag[1].isdigit() else 0
            text_parts: list[str] = []
            j = i + 1
            while j < len(tokens) and tokens[j].type != "heading_close":
                if tokens[j].type == "inline" and tokens[j].children:
                    text_parts.append(_collect_inline_text(tokens[j].children))
                j += 1
            headings.append((level, "".join(text_parts).strip()))

        elif tok.type == "list_item_open":
            item_parts: list[str] = []
            depth = 1
            j = i + 1
            while j < len(tokens) and depth > 0:
                if tokens[j].type == "list_item_open":
                    depth += 1
                elif tokens[j].type == "list_item_close":
                    depth -= 1
                elif depth == 1 and tokens[j].type == "inline" and tokens[j].children:
                    item_parts.append(_collect_inline_text(tokens[j].children))
                j += 1
            combined = " ".join(part.strip() for part in item_parts if part.strip())
            if combined:
                list_item_texts.append((base_line, combined))

        if tok.type == "inline" and tok.children:
            _extract_inline_items(tok.children, base_line, links, code_spans)
            prose_text = _collect_inline_prose(tok.children)
            if prose_text:
                for offset, chunk in enumerate(prose_text.splitlines()):
                    if chunk.strip():
                        prose_lines.append((base_line + offset, chunk))

        i += 1

    return ParsedMarkdown(
        links=links,
        headings=headings,
        prose_lines=prose_lines,
        code_spans=code_spans,
        fences=fences,
        list_item_texts=list_item_texts,
    )


def _collect_inline_text(children: Sequence[Token]) -> str:
    parts: list[str] = []
    for child in children:
        if child.type in {"text", "code_inline"}:
            parts.append(child.content)
        elif child.type in {"softbreak", "hardbreak"}:
            parts.append(" ")
    return "".join(parts)


def _collect_inline_prose(children: Sequence[Token]) -> str:
    parts: list[str] = []
    for child in children:
        if child.type == "text":
            parts.append(child.content)
        elif child.type in {"softbreak", "hardbreak"}:
            parts.append("\n")
    return "".join(parts)


def _extract_inline_items(
    children: Sequence[Token],
    base_line: int,
    links_out: list[tuple[str, int]],
    code_spans_out: list[tuple[str, int]],
) -> None:
    line = base_line
    for child in children:
        if child.type in {"softbreak", "hardbreak"}:
            line += 1
        elif child.type == "link_open":
            href = child.attrGet("href")
            if isinstance(href, str) and href:
                links_out.append((href, line))
        elif child.type == "image":
            src = child.attrGet("src")
            if isinstance(src, str) and src:
                links_out.append((src, line))
        elif child.type == "code_inline" and child.content:
            code_spans_out.append((child.content.strip(), line))


def compute_heading_slugs(headings: Sequence[tuple[int, str]]) -> set[str]:
    slugs: set[str] = set()
    counts: dict[str, int] = {}
    for _, heading_text in headings:
        base = slugify_heading(heading_text)
        if not base:
            continue
        seen = counts.get(base, 0)
        counts[base] = seen + 1
        slugs.add(base if seen == 0 else f"{base}-{seen}")
    return slugs


def get_heading_slugs(path: Path, cache: dict[Path, set[str]]) -> set[str]:
    resolved = path.resolve()
    if resolved in cache:
        return cache[resolved]
    try:
        text = resolved.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        cache[resolved] = set()
        return cache[resolved]
    _, body, body_start_line = split_frontmatter(text)
    parsed = parse_markdown_info(body, body_start_line)
    slugs = compute_heading_slugs(parsed.headings)
    cache[resolved] = slugs
    return slugs


def count_file_lines(path: Path, cache: dict[Path, int]) -> int:
    resolved = path.resolve()
    if resolved in cache:
        return cache[resolved]
    try:
        content = resolved.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        cache[resolved] = 0
        return 0
    count = len(content.splitlines())
    cache[resolved] = count
    return count


def check_url_status(url: str, cache: dict[str, tuple[str, str] | None]) -> tuple[str, str] | None:
    """Return (level, message) on error, or None if reachable."""
    if url in cache:
        return cache[url]
    headers = {"User-Agent": "rigix-check-docs/1.0"}
    for method in ("HEAD", "GET"):
        req = urllib.request.Request(url, method=method, headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=URL_TIMEOUT_SECONDS) as resp:
                code = resp.status
                if 200 <= code < 400:
                    cache[url] = None
                    return None
                if code in {404, 410}:
                    result = ("FAIL", f"HTTP {code} for {url}")
                else:
                    result = ("WARN", f"HTTP {code} for {url}")
                cache[url] = result
                return result
        except urllib.error.HTTPError as exc:
            if method == "HEAD" and exc.code in {403, 405, 501}:
                continue
            if exc.code in {404, 410}:
                result = ("FAIL", f"HTTP {exc.code} for {url}")
            else:
                result = ("WARN", f"HTTP {exc.code} for {url}")
            cache[url] = result
            return result
        except Exception as exc:
            if method == "HEAD":
                continue
            result = ("WARN", f"unreachable URL ({exc.__class__.__name__}): {url}")
            cache[url] = result
            return result
    cache[url] = None
    return None


def check_file(
    path: Path,
    ctx: RepoContext,
    heading_cache: dict[Path, set[str]],
    line_count_cache: dict[Path, int],
    url_cache: dict[str, tuple[str, str] | None],
) -> tuple[list[Finding], int, list[tuple[int, str]], list[tuple[int, str]], list[tuple[int, str]]]:
    """Validate one Markdown file.

    Returns (findings, token_count, headings, duplicate_candidates, research_headings).
    """
    findings: list[Finding] = []
    rel = display_path(path, ctx.repo_root)

    try:
        raw_bytes = path.read_bytes()
        text = raw_bytes.decode("utf-8")
    except OSError as exc:
        return [Finding("FAIL", rel, 1, "read-error", f"cannot read file: {exc}")], 0, [], [], []
    except UnicodeDecodeError as exc:
        return [Finding("FAIL", rel, 1, "utf8", f"invalid UTF-8: {exc}")], 0, [], [], []

    byte_count = len(raw_bytes)
    raw_lines = text.splitlines()
    line_count = len(raw_lines)
    token_count = count_tokens(text)

    if byte_count >= MAX_DOC_BYTES and not is_research_doc(rel):
        findings.append(
            Finding(
                "FAIL",
                rel,
                1,
                "byte-cap",
                f"{byte_count} bytes exceeds limit (< {MAX_DOC_BYTES} bytes)",
            )
        )

    skill = is_skill_doc(rel)
    if skill:
        if line_count >= MAX_SKILL_LINES:
            findings.append(
                Finding(
                    "FAIL",
                    rel,
                    1,
                    "skill-line-cap",
                    f"{line_count} lines exceeds limit (< {MAX_SKILL_LINES} lines)",
                )
            )
        if token_count >= MAX_SKILL_TOKENS_WARN:
            findings.append(
                Finding(
                    "WARN",
                    rel,
                    1,
                    "skill-token-budget",
                    f"{token_count} tokens reaches advisory cap (< {MAX_SKILL_TOKENS_WARN} tokens)",
                )
            )

    _check_secrets(rel, raw_lines, findings)

    raw_yaml, body, body_start_line = split_frontmatter(text)
    if has_unclosed_frontmatter(text):
        findings.append(Finding("FAIL", rel, 1, "frontmatter-syntax", "unclosed YAML frontmatter delimiter '---'"))
    elif skill:
        _check_skill_frontmatter(rel, raw_yaml, findings)
    elif is_rule_doc(rel) and raw_yaml is not None:
        _check_rule_frontmatter(rel, raw_yaml, findings)

    parsed = parse_markdown_info(body, body_start_line)

    heading_cache[path.resolve()] = compute_heading_slugs(parsed.headings)
    line_count_cache[path.resolve()] = line_count

    if is_adr_doc(rel):
        h2_titles = {title.strip().lower() for level, title in parsed.headings if level == 2}
        for required in REQUIRED_ADR_HEADINGS:
            if required.lower() not in h2_titles:
                findings.append(
                    Finding(
                        "FAIL",
                        rel,
                        1,
                        "adr-structure",
                        f"missing required '## {required}' heading",
                    )
                )

    model_delta = is_model_delta_doc(rel)
    if model_delta:
        _check_model_delta(rel, raw_lines, parsed, findings)

    if rel == "docs/agents/kaneo-comment-protocol.md":
        _check_kaneo_templates(rel, parsed.fences, findings)

    for line_no, prose in parsed.prose_lines:
        for match in STALE_RUBRIC_RE.finditer(prose):
            findings.append(
                Finding(
                    "FAIL",
                    rel,
                    line_no,
                    "stale-rubric-token",
                    f"retired scoring token '{match.group(0)}' (use 0-100 deduction rubric)",
                )
            )

    for raw_target, line_no in parsed.links:
        _check_link(path, rel, raw_target, line_no, raw_lines, ctx, heading_cache, line_count_cache, url_cache, findings)

    if not is_research_doc(rel):
        _check_code_spans(rel, parsed.code_spans, ctx, findings)

    if not is_research_doc(rel):
        for line_no, item_text in parsed.list_item_texts:
            words = len(item_text.split())
            if words > MAX_DELTA_SKILL_BULLET_WORDS_WARN:
                findings.append(
                    Finding(
                        "WARN",
                        rel,
                        line_no,
                        "bullet-density",
                        f"list item has {words} words (advisory max {MAX_DELTA_SKILL_BULLET_WORDS_WARN})",
                    )
                )

    dup_candidates: list[tuple[int, str]] = []
    if is_duplication_scope_doc(rel):
        for line_no, item_text in parsed.list_item_texts:
            norm = WHITESPACE_RUN_RE.sub(" ", item_text.strip().lower())
            if len(norm) >= MIN_DUPLICATE_RULE_CHARS:
                dup_candidates.append((line_no, norm))

    research_headings = parsed.headings if is_research_doc(rel) else []
    return findings, token_count, parsed.headings, dup_candidates, research_headings


def _check_secrets(rel: str, raw_lines: Sequence[str], findings: list[Finding]) -> None:
    for idx, line in enumerate(raw_lines, start=1):
        for label, pattern in SECRET_PATTERNS:
            if pattern.search(line):
                findings.append(
                    Finding(
                        "FAIL",
                        rel,
                        idx,
                        "secret-leak",
                        f"possible hardcoded secret detected ({label}; value redacted)",
                    )
                )


def _check_model_delta(
    rel: str,
    raw_lines: Sequence[str],
    parsed: ParsedMarkdown,
    findings: list[Finding],
) -> None:
    head_text = "\n".join(raw_lines[:10])
    if "**Precedence**:" not in head_text:
        findings.append(
            Finding("FAIL", rel, 1, "model-delta-layout", "missing top-level '**Precedence**:' override header")
        )
    for _, _, fence_line in parsed.fences:
        findings.append(
            Finding(
                "FAIL",
                rel,
                fence_line,
                "model-delta-layout",
                "fenced code block not allowed inside standalone model *-deltas.md",
            )
        )
    own_name = Path(rel).name
    for idx, line in enumerate(raw_lines, start=1):
        if "docs/research/" in line or re.search(r"\bgemini-(?:hydrogen|helium)\.md\b", line):
            findings.append(
                Finding(
                    "FAIL",
                    rel,
                    idx,
                    "model-delta-standalone",
                    "model *-deltas.md must not reference docs/research/* files",
                )
            )
        for match in re.finditer(r"\b([a-z0-9-]+-deltas\.md)\b", line):
            other = match.group(1)
            if other != own_name and other != "code-review-deltas.md":
                findings.append(
                    Finding(
                        "FAIL",
                        rel,
                        idx,
                        "model-delta-standalone",
                        f"model *-deltas.md must not cross-reference sibling '{other}'",
                    )
                )


def _check_kaneo_templates(
    rel: str,
    fences: Sequence[tuple[str, str, int]],
    findings: list[Finding],
) -> None:
    for info, content, start_line in fences:
        if info == "markdown" and content.lstrip().startswith("### "):
            if "- **Thread**: <threadId>" not in content:
                first_line = content.strip().splitlines()[0][:60]
                findings.append(
                    Finding(
                        "FAIL",
                        rel,
                        start_line,
                        "kaneo-template-thread",
                        f"template '{first_line}' missing mandatory '- **Thread**: <threadId>'",
                    )
                )


def _check_code_spans(
    rel: str,
    code_spans: Sequence[tuple[str, int]],
    ctx: RepoContext,
    findings: list[Finding],
) -> None:
    for span, line_no in code_spans:
        if not span:
            continue

        # Check ./dev.sh <subcommand>
        dev_match = DEV_SH_CMD_RE.match(span)
        if dev_match and ctx.dev_subcommands:
            subcmd = dev_match.group(1)
            if subcmd not in ctx.dev_subcommands:
                findings.append(
                    Finding(
                        "FAIL",
                        rel,
                        line_no,
                        "cli-subcommand",
                        f"unknown './dev.sh' subcommand '{subcmd}' (valid: {', '.join(sorted(ctx.dev_subcommands))})",
                    )
                )
            continue

        # Check pnpm --filter web <script>
        pnpm_match = PNPM_WEB_CMD_RE.match(span)
        if pnpm_match and ctx.web_scripts:
            script = pnpm_match.group(1)
            if script not in ctx.web_scripts:
                findings.append(
                    Finding(
                        "FAIL",
                        rel,
                        line_no,
                        "cli-subcommand",
                        f"unknown 'pnpm --filter web' script '{script}'",
                    )
                )
            continue

        # Check backticked repo-relative paths
        if span.startswith(REPO_PATH_PREFIXES):
            if any(ch in span for ch in ("*", "<", ">", "{", "}", " ", "\t")):
                continue
            if "..." in span or "…" in span or "$" in span:
                continue
            clean = span.split("#", 1)[0]
            clean = LINE_SUFFIX_RE.sub("", clean)
            if not clean:
                continue
            normalized = clean.rstrip("/")
            if not (ctx.repo_root / clean).exists():
                if normalized in PLANNED_PATHS:
                    continue
                findings.append(
                    Finding(
                        "FAIL",
                        rel,
                        line_no,
                        "backticked-path",
                        f"backticked repo path does not exist: {span}",
                    )
                )


def _check_skill_frontmatter(rel: str, raw_yaml: str | None, findings: list[Finding]) -> None:
    if raw_yaml is None:
        findings.append(
            Finding("FAIL", rel, 1, "skill-frontmatter", "missing YAML frontmatter with 'name' and 'description'")
        )
        return
    try:
        parsed = yaml.safe_load(raw_yaml)
    except yaml.YAMLError as exc:
        findings.append(Finding("FAIL", rel, 1, "skill-frontmatter", f"invalid YAML: {exc}"))
        return
    if not isinstance(parsed, dict):
        findings.append(Finding("FAIL", rel, 1, "skill-frontmatter", "YAML frontmatter must be a mapping"))
        return

    keys = {str(k) for k in parsed.keys()}
    extra = sorted(keys - REQUIRED_SKILL_FRONTMATTER_KEYS)
    missing = sorted(REQUIRED_SKILL_FRONTMATTER_KEYS - keys)
    if extra:
        findings.append(
            Finding(
                "FAIL",
                rel,
                1,
                "skill-frontmatter",
                f"unexpected frontmatter key(s): {', '.join(extra)} (only 'name' and 'description' allowed)",
            )
        )
    if missing:
        findings.append(
            Finding(
                "FAIL",
                rel,
                1,
                "skill-frontmatter",
                f"missing required frontmatter key(s): {', '.join(missing)}",
            )
        )
    for key in sorted(REQUIRED_SKILL_FRONTMATTER_KEYS & keys):
        val = parsed.get(key)
        if not isinstance(val, str) or not val.strip():
            findings.append(
                Finding(
                    "FAIL",
                    rel,
                    1,
                    "skill-frontmatter",
                    f"frontmatter key '{key}' must be a non-empty string",
                )
            )


def _check_rule_frontmatter(rel: str, raw_yaml: str, findings: list[Finding]) -> None:
    try:
        parsed = yaml.safe_load(raw_yaml)
    except yaml.YAMLError as exc:
        findings.append(Finding("FAIL", rel, 1, "rule-frontmatter", f"invalid YAML: {exc}"))
        return
    if isinstance(parsed, dict) and "paths" in parsed:
        findings.append(
            Finding(
                "FAIL",
                rel,
                1,
                "rule-frontmatter",
                "use 'globs:' instead of 'paths:' in .agents/rules/*.md frontmatter",
            )
        )


def _check_link(
    source_path: Path,
    rel: str,
    raw_target: str,
    line_no: int,
    raw_lines: Sequence[str],
    ctx: RepoContext,
    heading_cache: dict[Path, set[str]],
    line_count_cache: dict[Path, int],
    url_cache: dict[str, tuple[str, str] | None],
    findings: list[Finding],
) -> None:
    parsed = urlsplit(raw_target)
    scheme = parsed.scheme.lower()
    if scheme in {"http", "https"}:
        if is_research_doc(rel) and 1 <= line_no <= len(raw_lines):
            if not ISO_DATE_RE.search(raw_lines[line_no - 1]):
                findings.append(
                    Finding(
                        "WARN",
                        rel,
                        line_no,
                        "research-citation-date",
                        f"external link lacks adjacent YYYY-MM-DD date: {raw_target}",
                    )
                )
        if ctx.check_urls:
            status = check_url_status(raw_target, url_cache)
            if status is not None:
                findings.append(Finding(status[0], rel, line_no, "url-liveness", status[1]))
        return
    if scheme in EXTERNAL_SCHEMES or parsed.netloc:
        return

    path_part = unquote(parsed.path)
    fragment = unquote(parsed.fragment)

    if not path_part:
        if fragment:
            _check_fragment(source_path, rel, raw_target, fragment, line_no, heading_cache, line_count_cache, findings)
        return

    target_path = (source_path.parent / path_part).resolve()
    if not target_path.exists():
        findings.append(
            Finding(
                "FAIL",
                rel,
                line_no,
                "broken-link",
                f"relative target does not exist: {raw_target}",
            )
        )
        return

    if fragment:
        _check_fragment(target_path, rel, raw_target, fragment, line_no, heading_cache, line_count_cache, findings)


def _check_fragment(
    target_path: Path,
    rel: str,
    raw_target: str,
    fragment: str,
    line_no: int,
    heading_cache: dict[Path, set[str]],
    line_count_cache: dict[Path, int],
    findings: list[Finding],
) -> None:
    if not target_path.is_file():
        findings.append(
            Finding(
                "FAIL",
                rel,
                line_no,
                "invalid-anchor",
                f"fragment '#{fragment}' targets a non-file path: {raw_target}",
            )
        )
        return

    line_match = LINE_ANCHOR_RE.match(fragment)
    if line_match:
        start = int(line_match.group(1))
        end = int(line_match.group(2)) if line_match.group(2) else start
        total_lines = count_file_lines(target_path, line_count_cache)
        if start < 1 or end < start or end > total_lines:
            findings.append(
                Finding(
                    "FAIL",
                    rel,
                    line_no,
                    "invalid-line-anchor",
                    f"line anchor '#{fragment}' out of range for {total_lines}-line file: {raw_target}",
                )
            )
        return

    if target_path.suffix.lower() == ".md":
        slugs = get_heading_slugs(target_path, heading_cache)
        if fragment.lower() not in slugs:
            findings.append(
                Finding(
                    "FAIL",
                    rel,
                    line_no,
                    "invalid-heading-anchor",
                    f"heading anchor '#{fragment}' not found in target: {raw_target}",
                )
            )


def _check_cross_file_rules(
    model_delta_h2: dict[str, list[str]],
    dup_index: dict[str, list[tuple[str, int]]],
    research_headings: dict[str, list[tuple[int, str]]],
    findings: list[Finding],
) -> None:
    # 1. Model *-deltas.md identical ## section headings
    if len(model_delta_h2) >= 2:
        items = sorted(model_delta_h2.items())
        baseline_name, baseline_h2 = items[0]
        for other_name, other_h2 in items[1:]:
            if other_h2 != baseline_h2:
                findings.append(
                    Finding(
                        "FAIL",
                        other_name,
                        1,
                        "model-delta-layout",
                        f"'##' headings differ from {baseline_name}: {other_h2} vs {baseline_h2}",
                    )
                )

    # 2. Exact cross-file duplicate rule lines
    for norm_text, occurrences in sorted(dup_index.items()):
        distinct_files = sorted({f for f, _ in occurrences})
        if len(distinct_files) >= 2:
            if all(f in STANDALONE_DUPLICATION_EXEMPT for f in distinct_files):
                continue
            snippet = norm_text[:72] + ("…" if len(norm_text) > 72 else "")
            first_file, first_line = occurrences[0]
            findings.append(
                Finding(
                    "WARN",
                    first_file,
                    first_line,
                    "duplicate-rule-line",
                    f"repeated in {', '.join(distinct_files)}: '{snippet}'",
                )
            )

    # 3. Sibling Gemini model research doc section parity
    hydrogen_key = "docs/research/gemini-hydrogen.md"
    helium_key = "docs/research/gemini-helium.md"
    if hydrogen_key in research_headings and helium_key in research_headings:
        def section_keys(heads: Sequence[tuple[int, str]]) -> list[str]:
            keys: list[str] = []
            for level, title in heads:
                if level == 2:
                    m = TIER_PREFIX_RE.match(title)
                    if m:
                        keys.append(m.group(1))
                elif level == 3:
                    m = SUBSECTION_NUM_RE.match(title)
                    if m:
                        keys.append(m.group(1))
            return keys

        h_keys = section_keys(research_headings[hydrogen_key])
        he_keys = section_keys(research_headings[helium_key])
        if h_keys != he_keys:
            findings.append(
                Finding(
                    "WARN",
                    helium_key,
                    1,
                    "research-peer-parity",
                    f"section keys differ from {hydrogen_key}: {he_keys} vs {h_keys}",
                )
            )


def discover_repo_markdown(repo_root: Path, include_research: bool) -> list[Path]:
    result = subprocess.run(
        ["git", "-C", str(repo_root), "ls-files", "*.md"],
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode != 0:
        raise RuntimeError(f"git ls-files failed: {result.stderr.strip()}")
    paths: list[Path] = []
    for line in sorted(result.stdout.splitlines()):
        rel = line.strip()
        if not rel:
            continue
        if not include_research and rel.startswith("docs/research/"):
            continue
        paths.append(repo_root / rel)
    return paths


def run_checks(
    paths: Sequence[Path],
    ctx: RepoContext,
    check_aggregate_rules_budget: bool,
) -> list[Finding]:
    heading_cache: dict[Path, set[str]] = {}
    line_count_cache: dict[Path, int] = {}
    url_cache: dict[str, tuple[str, str] | None] = {}
    all_findings: list[Finding] = []
    aggregate_rules_tokens = 0
    seen_aggregate_paths: set[Path] = set()
    model_delta_h2: dict[str, list[str]] = {}
    dup_index: dict[str, list[tuple[str, int]]] = defaultdict(list)
    research_headings: dict[str, list[tuple[int, str]]] = {}

    for path in paths:
        rel = display_path(path, ctx.repo_root)
        file_findings, tokens, headings, dup_candidates, res_heads = check_file(
            path, ctx, heading_cache, line_count_cache, url_cache
        )
        all_findings.extend(file_findings)
        if check_aggregate_rules_budget and is_aggregate_rules_doc(rel):
            resolved = path.resolve()
            if resolved not in seen_aggregate_paths:
                seen_aggregate_paths.add(resolved)
                aggregate_rules_tokens += tokens
        if is_model_delta_doc(rel):
            model_delta_h2[rel] = [title for level, title in headings if level == 2]
        for line_no, norm in dup_candidates:
            dup_index[norm].append((rel, line_no))
        if res_heads:
            research_headings[rel] = res_heads

    _check_cross_file_rules(model_delta_h2, dup_index, research_headings, all_findings)

    if check_aggregate_rules_budget:
        for planned_rel, owner in sorted(PLANNED_PATHS.items()):
            if (ctx.repo_root / planned_rel).exists():
                all_findings.append(
                    Finding(
                        "WARN",
                        "scripts/check-docs.py",
                        1,
                        "stale-planned-path",
                        f"'{planned_rel}' now exists on disk (remove PLANNED_PATHS entry for {owner})",
                    )
                )
        if aggregate_rules_tokens > MAX_AGGREGATE_RULES_TOKENS_WARN:
            all_findings.append(
                Finding(
                    "WARN",
                    "AGENTS.md",
                    1,
                    "aggregate-rules-token-budget",
                    f"aggregate rules docs total {aggregate_rules_tokens} tokens (> {MAX_AGGREGATE_RULES_TOKENS_WARN})",
                )
            )

    return all_findings


def run_self_test() -> int:
    """Verify every rule passes a clean fixture and catches a known-bad fixture."""
    failures: list[str] = []

    def expect(name: str, ok: bool, detail: str) -> None:
        if ok:
            print(f"PASS self-test: {name}")
        else:
            failures.append(f"{name}: {detail}")
            print(f"FAIL self-test: {name}: {detail}")

    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / ".agent" / "skills" / "good").mkdir(parents=True)
        (root / ".agent" / "skills" / "bad").mkdir(parents=True)
        (root / ".agent" / "skills" / "tok").mkdir(parents=True)
        (root / ".agents" / "rules").mkdir(parents=True)
        (root / "docs" / "adr").mkdir(parents=True)
        (root / "docs" / "agents").mkdir(parents=True)
        (root / "docs" / "research").mkdir(parents=True)

        ctx = RepoContext(
            repo_root=root,
            dev_subcommands=frozenset({"dev", "doctor"}),
            web_scripts=frozenset({"test", "lint"}),
            check_urls=False,
        )

        # Clean baseline fixtures
        helper = root / "docs" / "helper.md"
        helper.write_text("# Helper\n\nLine 3\nLine 4\n", encoding="utf-8")

        big_research = root / "docs" / "research" / "big-research.md"
        big_research.write_text(
            "r" * (MAX_DOC_BYTES + 100) + "\nSee [ok](https://example.com) (`2026-12-25`).\n",
            encoding="utf-8",
        )

        good_skill = root / ".agent" / "skills" / "good" / "SKILL.md"
        good_skill.write_text(
            "---\nname: good\ndescription: Clean skill.\n---\n\n# Good\n\n"
            "See [helper](../../../docs/helper.md#L1-L4) and [heading](../../../docs/helper.md#helper).\n"
            "Run `./dev.sh doctor` or `pnpm --filter web test` with `docs/helper.md`.\n"
            "Ignore `>= 90` in inline code.\n\n```\n0-10\n```\n",
            encoding="utf-8",
        )
        good_adr = root / "docs" / "adr" / "0001-good.md"
        good_adr.write_text("# 0001: Good ADR\n\n## Status\nAccepted\n\n## Context\nWhy.\n", encoding="utf-8")
        good_rule = root / ".agents" / "rules" / "good.md"
        good_rule.write_text("---\nglobs: '*.rs'\n---\n\n# Good Rule\n", encoding="utf-8")
        shared_standalone = "This standalone harness rule is deliberately longer than eighty characters to verify exempt parity."
        good_h_delta = root / "docs" / "agents" / "hydrogen-deltas.md"
        good_h_delta.write_text(
            f"# Hydrogen\n\n**Precedence**: Overrides.\n\n## 1. Runtime\n- {shared_standalone}\n",
            encoding="utf-8",
        )
        good_he_delta = root / "docs" / "agents" / "helium-deltas.md"
        good_he_delta.write_text(
            f"# Helium\n\n**Precedence**: Overrides.\n\n## 1. Runtime\n- {shared_standalone}\n",
            encoding="utf-8",
        )
        good_kaneo = root / "docs" / "agents" / "kaneo-comment-protocol.md"
        good_kaneo.write_text(
            "# Kaneo\n\n```markdown\n### Assignment: RGX-1\n- **Thread**: <threadId>\n```\n",
            encoding="utf-8",
        )

        clean_findings = run_checks(
            [helper, big_research, good_skill, good_adr, good_rule, good_h_delta, good_he_delta, good_kaneo],
            ctx,
            check_aggregate_rules_budget=False,
        )
        expect("clean fixtures pass", len(clean_findings) == 0, f"got {[f.format() for f in clean_findings]}")

        # Known-bad FAIL fixtures
        big_doc = root / "docs" / "big.md"
        big_doc.write_text("a" * MAX_DOC_BYTES, encoding="utf-8")

        fake_sk = "sk-" + "A" * 24
        bad_skill = root / ".agent" / "skills" / "bad" / "SKILL.md"
        bad_skill.write_text(
            "---\nname: bad\ndescription: Bad skill.\nextra: nope\n---\n\n"
            + "\n".join(f"line {i}" for i in range(MAX_SKILL_LINES))
            + f"\nScore >= 90 or 8/10. Secret {fake_sk}.\n"
            + "[missing](missing.md)\n"
            + "[badline](../../../docs/helper.md#L1-L99)\n"
            + "[badhead](../../../docs/helper.md#nonexistent)\n"
            + "Run `./dev.sh bogus`, `pnpm --filter web bogus`, check `docs/nope.md`.\n"
            + "- " + ("word " * 65) + "\n",
            encoding="utf-8",
        )

        bad_adr = root / "docs" / "adr" / "0002-bad.md"
        bad_adr.write_text("# 0002: Bad ADR\n\n## Decision\nMissing Status and Context.\n", encoding="utf-8")

        bad_rule = root / ".agents" / "rules" / "bad.md"
        bad_rule.write_text("---\npaths: '*.ts'\n---\n\n# Bad Rule\n", encoding="utf-8")

        bad_h_delta = root / "docs" / "agents" / "hydrogen-deltas.md"
        bad_h_delta.write_text(
            "# Hydrogen\n\n## 1. Runtime\n- See helium-deltas.md and docs/research/gemini-hydrogen.md.\n\n```sh\necho hi\n```\n",
            encoding="utf-8",
        )
        bad_he_delta = root / "docs" / "agents" / "helium-deltas.md"
        bad_he_delta.write_text("# Helium\n\n**Precedence**: Overrides.\n\n## 2. Different\n- Ok.\n", encoding="utf-8")

        bad_kaneo = root / "docs" / "agents" / "kaneo-comment-protocol.md"
        bad_kaneo.write_text("# Kaneo\n\n```markdown\n### Assignment: RGX-1\n- **Branch**: main\n```\n", encoding="utf-8")

        # Duplicate rule line across two docs/agents/ files
        dup_line = "This exact rule sentence is deliberately longer than eighty characters to verify duplicate detection."
        dup_a = root / "docs" / "agents" / "dup-a.md"
        dup_a.write_text(f"# A\n\n- {dup_line}\n", encoding="utf-8")
        dup_b = root / "docs" / "agents" / "dup-b.md"
        dup_b.write_text(f"# B\n\n- {dup_line}\n", encoding="utf-8")

        # Research citation date & peer parity fixtures
        res_h = root / "docs" / "research" / "gemini-hydrogen.md"
        res_h.write_text("## Tier 1: Core\n### 1.1 Intro\nSee [x](https://example.com) with no date.\n", encoding="utf-8")
        res_he = root / "docs" / "research" / "gemini-helium.md"
        res_he.write_text("## Tier 1: Core\n### 1.1 Intro\n### 1.2 Extra\n", encoding="utf-8")

        # Token budget warning fixture
        token_skill = root / ".agent" / "skills" / "tok" / "SKILL.md"
        token_skill.write_text(
            "---\nname: tok\ndescription: Token test.\n---\n\n" + ("a+b=c; " * 3000),
            encoding="utf-8",
        )
        token_findings = run_checks([token_skill], ctx, check_aggregate_rules_budget=False)
        expect(
            "skill-token-budget warns",
            any(f.level == "WARN" and f.rule == "skill-token-budget" for f in token_findings),
            f"got {[f.format() for f in token_findings]}",
        )

        bad_findings = run_checks(
            [big_doc, bad_skill, bad_adr, bad_rule, bad_h_delta, bad_he_delta, bad_kaneo, dup_a, dup_b, res_h, res_he],
            ctx,
            check_aggregate_rules_budget=False,
        )
        fail_rules = {f.rule for f in bad_findings if f.level == "FAIL"}
        warn_rules = {f.rule for f in bad_findings if f.level == "WARN"}

        expected_fail = {
            "byte-cap",
            "skill-line-cap",
            "skill-frontmatter",
            "stale-rubric-token",
            "broken-link",
            "invalid-line-anchor",
            "invalid-heading-anchor",
            "adr-structure",
            "rule-frontmatter",
            "secret-leak",
            "cli-subcommand",
            "backticked-path",
            "model-delta-layout",
            "model-delta-standalone",
            "kaneo-template-thread",
        }
        expected_warn = {
            "bullet-density",
            "duplicate-rule-line",
            "research-citation-date",
            "research-peer-parity",
        }
        missing_fail = sorted(expected_fail - fail_rules)
        missing_warn = sorted(expected_warn - warn_rules)
        expect("all FAIL rules trigger", not missing_fail, f"missing: {missing_fail}; got {sorted(fail_rules)}")
        expect("all WARN rules trigger", not missing_warn, f"missing: {missing_warn}; got {sorted(warn_rules)}")

        # Ensure secret redaction never echoes the fake secret
        secret_msgs = [f.message for f in bad_findings if f.rule == "secret-leak"]
        expect("secret-leak redacts raw value", bool(secret_msgs) and all(fake_sk not in m for m in secret_msgs), f"got {secret_msgs}")

        # Planned-path allowlist & stale-entry detection
        planned_doc = root / "docs" / "planned-ref.md"
        planned_doc.write_text("Future path `.agents/skills` and `ui/tauri/`.\n", encoding="utf-8")
        planned_findings = run_checks([planned_doc], ctx, check_aggregate_rules_budget=False)
        expect("PLANNED_PATHS skips missing planned paths", len(planned_findings) == 0, f"got {[f.format() for f in planned_findings]}")

        # In temp root, `.agents/rules` exists -> must trigger stale-planned-path WARN in whole-repo mode
        stale_findings = run_checks([planned_doc], ctx, check_aggregate_rules_budget=True)
        expect(
            "stale-planned-path warns when allowlisted path exists",
            any(f.level == "WARN" and f.rule == "stale-planned-path" and ".agents/rules" in f.message for f in stale_findings),
            f"got {[f.format() for f in stale_findings]}",
        )

        # Report-all check
        skill_errors = [f for f in bad_findings if f.path.endswith("bad/SKILL.md")]
        expect("report-all collects multiple violations per file", len(skill_errors) >= 10, f"got {len(skill_errors)}")

        # Explicit non-.md paths are skipped without triggering Markdown byte-cap
        non_md_script = root / "helper.py"
        non_md_script.write_text("# " + ("x" * (MAX_DOC_BYTES + 100)) + "\n", encoding="utf-8")
        expect("explicit non-.md paths are skipped", main([str(non_md_script)]) == 0, "expected non-.md path to be skipped")

        # Multi-label dev.sh case arm parsing (e.g. help|--help|-h)
        dev_sh_fixture = root / "dev.sh"
        dev_sh_fixture.write_text("case \"$cmd\" in\n  doctor)\n    ;;\n  help|--help|-h)\n    ;;\nesac\n", encoding="utf-8")
        dev_ctx = build_repo_context(root)
        expect(
            "dev.sh multi-label case arm parses help without flags",
            dev_ctx.dev_subcommands == frozenset({"doctor", "help"}),
            f"got {sorted(dev_ctx.dev_subcommands)}",
        )

        # Symlinked CLAUDE.md -> AGENTS.md must not double-count aggregate_rules_tokens
        agents_doc = root / "AGENTS.md"
        agents_doc.write_text("# Agents\n\n" + ("word " * 11_000) + "\n", encoding="utf-8")
        claude_link = root / "CLAUDE.md"
        claude_link.symlink_to(agents_doc)
        dedup_findings = run_checks([agents_doc, claude_link], ctx, check_aggregate_rules_budget=True)
        expect(
            "symlinked CLAUDE.md does not double-count aggregate rules tokens",
            not any(f.rule == "aggregate-rules-token-budget" for f in dedup_findings),
            f"got {[f.format() for f in dedup_findings]}",
        )

    if failures:
        print(f"FAIL: self-test ({len(failures)} failed)")
        return 1
    print("PASS: self-test")
    return 0


def parse_args(argv: Sequence[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Check Rigix Markdown docs, skills, and ADRs without mutating files.",
    )
    parser.add_argument(
        "paths",
        nargs="*",
        help="Optional Markdown file paths to check. Defaults to all tracked .md files (excluding docs/research/*).",
    )
    parser.add_argument(
        "--include-research",
        action="store_true",
        help="Include docs/research/* when scanning the whole repo.",
    )
    parser.add_argument(
        "--check-urls",
        action="store_true",
        help="Opt-in network check verifying external http(s) URLs (cached HEAD/GET).",
    )
    parser.add_argument(
        "--self-test",
        action="store_true",
        help="Run built-in temporary fixture tests for every rule and exit.",
    )
    return parser.parse_args(argv)


def main(argv: Sequence[str] | None = None) -> int:
    args = parse_args(argv)
    if args.self_test:
        return run_self_test()

    repo_root = Path.cwd().resolve()
    ctx = build_repo_context(repo_root, check_urls=args.check_urls)
    whole_repo = len(args.paths) == 0

    if whole_repo:
        try:
            targets = discover_repo_markdown(repo_root, include_research=args.include_research)
        except RuntimeError as exc:
            print(f"ERROR: {exc}", file=sys.stderr)
            return 2
    else:
        targets = []
        missing_paths: list[str] = []
        for raw in args.paths:
            p = Path(raw)
            if not p.exists():
                missing_paths.append(raw)
            elif p.suffix.lower() == ".md":
                targets.append(p)
        if missing_paths:
            for raw in missing_paths:
                print(f"ERROR: path not found: {raw}", file=sys.stderr)
            return 2

    findings = run_checks(targets, ctx, check_aggregate_rules_budget=whole_repo)
    for finding in findings:
        print(finding.format())

    errors = sum(1 for f in findings if f.level == "FAIL")
    warnings = sum(1 for f in findings if f.level == "WARN")
    status = "FAIL" if errors > 0 else "PASS"
    print(f"{status}: {len(targets)} files checked, {errors} errors, {warnings} warnings")
    return 1 if errors > 0 else 0


if __name__ == "__main__":
    raise SystemExit(main())
