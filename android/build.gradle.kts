allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val sharedBuildDirectory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.set(sharedBuildDirectory)
subprojects {
    layout.buildDirectory.set(sharedBuildDirectory.dir(name))
    evaluationDependsOn(":app")
}
