# R8 / ProGuard rules for release builds. Flutter's Gradle plugin picks this file up
# automatically (release builds are minified with R8).

# --- Google ML Kit (google_mlkit_face_detection) --------------------------------
# ML Kit wires its internal services through Firebase's ComponentDiscovery, which
# instantiates every ComponentRegistrar reflectively through its no-arg
# constructor. R8 "full mode" (the default since AGP 8) no longer keeps that
# constructor implicitly, so without this rule a release build logs
#   ComponentDiscovery: Could not instantiate ...FaceRegistrar
# and face detection then fails with "InputImageConverterError ... NullPointerException".
# (Debug builds are not minified, which is why they work without it.)
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(); }
-keep,allowshrinking interface com.google.firebase.components.ComponentRegistrar
