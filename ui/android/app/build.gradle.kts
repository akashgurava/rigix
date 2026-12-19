plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.ktlint)
    alias(libs.plugins.detekt)
}

android {
    namespace = "com.rigix.app"
    compileSdk {
        version =
            release(37) {
                minorApiLevel = 1
            }
    }

    defaultConfig {
        applicationId = "com.rigix.app"
        minSdk = 34
        targetSdk = 37
        versionCode = 1
        versionName = "0.1.0"

        val rigixBaseUrl =
            (project.findProperty("RIGIX_BASE_URL") as String?)
                ?: "http://192.168.1.2:8978"
        buildConfigField("String", "RIGIX_BASE_URL", "\"$rigixBaseUrl\"")
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    sourceSets {
        getByName("main") {
            kotlin.directories.add("build/generated/openapi/src/main/kotlin")
        }
    }

    lint {
        abortOnError = true
        warningsAsErrors = true
        disable +=
            listOf(
                "AndroidGradlePluginVersion",
                "GradleDependency",
                "NewerVersionAvailable",
                "MissingApplicationIcon",
            )
    }

    testOptions {
        unitTests.isReturnDefaultValues = true
    }
}

kotlin {
    compilerOptions {
        allWarningsAsErrors.set(true)
    }
}

ktlint {
    android.set(true)
    filter {
        exclude("**/generated/**")
    }
}

detekt {
    buildUponDefaultConfig = true
    parallel = true
    config.setFrom(files("$rootDir/detekt.yml"))
}

tasks.withType<io.gitlab.arturbosch.detekt.Detekt>().configureEach {
    exclude("**/generated/**")
}

val generateOpenApiModels =
    tasks.register<Exec>("generateOpenApiModels") {
        group = "openapi"
        description = "Generate Kotlin models from docs/specs/openapi.json using openapi-generator"
        val specFile = rootProject.file("../../docs/specs/openapi.json")
        val outDir = layout.buildDirectory.dir("generated/openapi")
        inputs.file(specFile)
        outputs.dir(outDir)
        commandLine(
            "openapi-generator",
            "generate",
            "-i",
            specFile.absolutePath,
            "-g",
            "kotlin",
            "--library",
            "jvm-retrofit2",
            "-o",
            outDir.get().asFile.absolutePath,
            "--package-name",
            "com.rigix.app.api",
            "--skip-validate-spec",
            "--global-property",
            "apis,models,supportingFiles,modelDocs=false,modelTests=false,apiDocs=false,apiTests=false",
        )
    }

tasks.named("preBuild") {
    dependsOn(generateOpenApiModels)
}

dependencies {
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.compose.foundation)
    implementation(libs.androidx.compose.ui)
    implementation(libs.androidx.activity.compose)
    implementation(libs.okhttp)
    implementation(libs.okhttp.logging.interceptor)
    implementation(libs.moshi.kotlin)
    implementation(libs.retrofit)
    implementation(libs.retrofit.converter.moshi)
    implementation(libs.retrofit.converter.scalars)
    testImplementation(libs.junit)
    testImplementation(libs.okhttp.mockwebserver)
    testImplementation(libs.kotlinx.coroutines.test)
}
