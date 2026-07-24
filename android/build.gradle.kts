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

    // Compatibility shims for old Flutter plugins (e.g. on_audio_query_android
    // 1.1.0) built against AGP 7 / Java 8, running under AGP 8 + JDK 17+.
    pluginManager.withPlugin("com.android.library") {
        val androidExt = extensions.findByName("android")
        // AGP 8 requires a namespace; old plugins only had a manifest package.
        if (androidExt != null) {
            runCatching {
                val getNamespace = androidExt.javaClass.getMethod("getNamespace")
                if (getNamespace.invoke(androidExt) == null) {
                    val manifest = file("src/main/AndroidManifest.xml")
                    if (manifest.exists()) {
                        val pkg = Regex("package=\"([^\"]+)\"")
                            .find(manifest.readText())?.groupValues?.get(1)
                        if (pkg != null) {
                            androidExt.javaClass
                                .getMethod("setNamespace", String::class.java)
                                .invoke(androidExt, pkg)
                        }
                    }
                }
            }
        }
        // Registered after AGP's own afterEvaluate, so these overrides win and
        // Java/Kotlin JVM targets stay consistent at 17.
        afterEvaluate {
            tasks.withType(JavaCompile::class.java).configureEach {
                sourceCompatibility = "17"
                targetCompatibility = "17"
            }
            tasks.matching { it.javaClass.name.contains("KotlinCompile") }
                .configureEach {
                    runCatching {
                        val ko = javaClass.getMethod("getKotlinOptions").invoke(this)
                        ko.javaClass
                            .getMethod("setJvmTarget", String::class.java)
                            .invoke(ko, "17")
                    }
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
