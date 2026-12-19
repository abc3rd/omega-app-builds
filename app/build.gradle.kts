import groovy.json.JsonSlurper
import java.net.URI

plugins { id("com.android.application") }

// Every folder in /apps with an app.json becomes one app (one Play bundle).
val appsDir = rootProject.file("apps")
@Suppress("UNCHECKED_CAST")
val apps = appsDir.listFiles()!!.filter { File(it, "app.json").exists() }.sortedBy { it.name }
    .associate { it.name to (JsonSlurper().parse(File(it, "app.json")) as Map<String, Any>) }

fun esc(s: String) = s.replace("\"", "\\\"")

android {
    namespace = "com.omegaui.twa"
    compileSdk = 36
    defaultConfig { minSdk = 23; targetSdk = 36 }
    flavorDimensions += "app"
    productFlavors {
        apps.forEach { (id, a) ->
            create(id) {
                dimension = "app"
                applicationId = a["packageId"] as String
                versionCode = (a["versionCode"] as Number).toInt()
                versionName = a["versionName"] as String
                val url = a["url"] as String
                val host = URI(url).host
                manifestPlaceholders["hostName"] = host
                manifestPlaceholders["defaultUrl"] = url
                resValue("string", "appName", a["name"] as String)
                resValue("string", "launcherName", a["name"] as String)
                resValue("string", "assetStatements", esc("[{\"relation\": [\"delegate_permission/common.handle_all_urls\"], \"target\": {\"namespace\": \"web\", \"site\": \"https://$host\"}}]"))
            }
        }
    }
    sourceSets { apps.keys.forEach { id -> getByName(id).res.directories.add("../apps/$id/res") } }
    buildFeatures { resValues = true }
    buildTypes { release { isMinifyEnabled = false } }
    compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
}
dependencies {
    implementation("com.google.androidbrowserhelper:androidbrowserhelper:2.6.2")
    add("deterministicdashboardImplementation", "com.google.androidbrowserhelper:billing:1.2.0")
}
