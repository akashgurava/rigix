plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.kotlin.serialization)
}

android {
    namespace = "com.rigix.app"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.rigix.app"
        minSdk = 34
        targetSdk = 36
        versionCode = 1
        versionName = "0.1.0"

        val rigixBaseUrl = (project.findProperty("RIGIX_BASE_URL") as String?)
            ?: "http://192.168.1.2:8978"
        buildConfigField("String", "RIGIX_BASE_URL", "\"$rigixBaseUrl\"")
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    sourceSets {
        getByName("main") {
            java.srcDir(layout.buildDirectory.dir("generated/openapi/src/main/kotlin"))
        }
    }
}

val generateOpenApiModels by tasks.registering(Exec::class) {
    group = "openapi"
    description = "Generate Kotlin models from docs/specs/openapi.json using openapi-generator"
    val specFile = rootProject.file("../../docs/specs/openapi.json")
    val outDir = layout.buildDirectory.dir("generated/openapi")
    inputs.file(specFile)
    outputs.dir(outDir)
    commandLine(
        "openapi-generator",
        "generate",
        "-i", specFile.absolutePath,
        "-g", "kotlin",
        "-o", outDir.get().asFile.absolutePath,
        "--package-name", "com.rigix.app.api",
        "--skip-validate-spec",
        "--global-property", "models,modelDocs=false,modelTests=false"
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
    implementation(libs.kotlinx.serialization.json)
    implementation(libs.moshi.kotlin)
    implementation(libs.retrofit)
    implementation(libs.retrofit.converter.moshi)
    testImplementation(libs.junit)
    testImplementation(libs.okhttp.mockwebserver)
    testImplementation(libs.kotlinx.coroutines.test)
}
