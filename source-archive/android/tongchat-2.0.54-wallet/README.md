# TongChat Android 2.0.54 native wallet delta

This provenance archive is generated from the signed Android 2.0.54 release APK, not original Java source. It stores disassembled smali for the new wallet dialog and the exact hook in the wallet button. It contains no APK, signing key, credentials, user records, or screenshots.

- Base: official `BowenToolkit-2.0.53.apk`, SHA-256 `de28c9167a77f82618ecbdcbc81cf6a76953694f25b010e58a2a1f4d11a580f1`.
- Candidate: `BowenToolkit-2.0.54.apk`, SHA-256 `bbe098753e99a6ec6700b9c1445863afffd80552f75b2f9417856595d5967d8b`. Package `com.dubaocheng.toolkit`, version code 68.
- Both APKs have the same certificate: `cc3b493d53efd79ba376bfd425449a2a827ad35efd636c45927b35d2a9d9d9ae`.
- Aside from signing metadata, only `AndroidManifest.xml` and `classes2.dex` differ, and `classes25.dex` is added. Its 13 classes contain the dialog and generated lambdas. The only disassembled class changed in `classes2.dex` is `NativeWalletRewardRow`, which replaces its browser launch with the dialog.
- The dialog uses the existing authenticated account API for the stable invitation link and screenshot reward, prompts before uploading a selected image, and relies on backend reward eligibility.

This is a review artifact, not a claim that rebuilding with a different toolchain will reproduce the signed APK byte-for-byte.
