// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "OfflineASR",
    platforms: [.iOS(.v17)],
    products: [.library(name:"TongASR",targets:["TongASR"])],
    targets: [
        .binaryTarget(name:"SherpaOnnxIOS",path:"Vendor/sherpa-onnx.xcframework"),
        .binaryTarget(name:"OnnxruntimeIOS",path:"Vendor/onnxruntime.xcframework"),
        .target(name:"TongASR",dependencies:["SherpaOnnxIOS","OnnxruntimeIOS"],
                linkerSettings:[.linkedLibrary("c++"),.linkedFramework("CoreFoundation"),.linkedFramework("Foundation"),.linkedFramework("CoreML"),.linkedFramework("Accelerate")])
    ]
)
