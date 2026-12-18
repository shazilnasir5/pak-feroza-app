val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

// Old -ktx artifacts (activity-ktx 1.5.1, lifecycle-runtime-ktx 2.5.1,
// collection-ktx 1.1.0, tracing-ktx 1.2.0) still bundle the Kotlin
// extension classes that newer base artifacts (activity 1.9.0,
// lifecycle-common 2.7.0, collection-jvm 1.4.2, tracing-android 1.3.0)
// now contain, producing duplicate-class errors. Force the -ktx
// artifacts up to the matching new versions, and drop the JVM variant
// of DataStore core (its classes are identical to datastore-core-android).
subprojects {
    configurations.all {
        resolutionStrategy {
            force(
                "androidx.activity:activity-ktx:1.9.0",
                "androidx.collection:collection-ktx:1.4.2",
                "androidx.lifecycle:lifecycle-runtime-ktx:2.7.0",
                "androidx.tracing:tracing-ktx:1.3.0"
            )
        }
        exclude(group = "androidx.datastore", module = "datastore-core-jvm")
    }
}

// Plugin dependencies (camera 1.6.1, coroutines 1.11.0, kotlin-stdlib
// 2.2.20) were compiled with Kotlin 2.1/2.2 metadata, which the project's
// Kotlin 1.9.25 compiler rejects. Skip the metadata version check so the
// 1.9 compiler can read them; the plugin sources themselves use only
// stable Kotlin APIs.
subprojects {
    tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
        kotlinOptions.freeCompilerArgs = kotlinOptions.freeCompilerArgs + "-Xskip-metadata-version-check"
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
