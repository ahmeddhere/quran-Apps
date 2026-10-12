allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
// The onnxruntime plugin (Hifz speech model, lib/features/hifz/) pins
// compileSdk 33 in its own build.gradle, but the AndroidX libraries the app
// pulls in require 34+, which fails the AAR metadata check. Raising only its
// compileSdk changes nothing at runtime. Registered before the
// evaluationDependsOn block below so the hook exists before the plugin
// project is evaluated.
subprojects {
    afterEvaluate {
        if (name == "onnxruntime") {
            extensions.configure<com.android.build.gradle.LibraryExtension>("android") {
                compileSdk = 36
            }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
