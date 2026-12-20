import Foundation
import RigixCore

guard !RigixCore.version.isEmpty else {
    fputs("FAIL: RigixCore.version must not be empty\n", stderr)
    exit(1)
}

print("PASS: RigixCoreChecks (version \(RigixCore.version))")
