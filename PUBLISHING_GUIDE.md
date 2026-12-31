# 🐾 Golden Paw — Appy Pie Publishing Guide

This guide details all assets, metadata, requirements, and exact step-by-step submission procedures to get **Golden Paw** published on **Appy Pie**.

---

## 📦 Ready-to-Use Publishing Assets

All metadata and graphics have been generated and packaged into standard directories:

| Asset | Specifications | Location |
|---|---|---|
| **App Title** | `Golden Paw` | [`fastlane/metadata/android/en-US/title.txt`](fastlane/metadata/android/en-US/title.txt) |
| **Short Description** | 72 chars (App stores max 80) | [`fastlane/metadata/android/en-US/short_description.txt`](fastlane/metadata/android/en-US/short_description.txt) |
| **Full Description** | Markdown / Feature highlights | [`fastlane/metadata/android/en-US/full_description.txt`](fastlane/metadata/android/en-US/full_description.txt) |
| **App Icon** | 512 × 512 PNG (Square, Hi-Res) | [`fastlane/metadata/android/en-US/images/icon.png`](fastlane/metadata/android/en-US/images/icon.png) |
| **Feature Graphic** | 1024 × 500 PNG (Banner) | [`fastlane/metadata/android/en-US/images/featureGraphic.png`](fastlane/metadata/android/en-US/images/featureGraphic.png) |
| **Open Source License** | MIT License | [`LICENSE`](LICENSE) |
| **Automated Cloud Builder**| GitHub Actions Release Workflow | [`.github/workflows/release-apk.yml`](.github/workflows/release-apk.yml) |
| **Existing Release APK** | Signed Android APK (74.5 MB) | [`build/web/golden-paw.apk`](build/web/golden-paw.apk) |
| **Privacy Policy URL** | Live HTTPS URL | `https://goldenpaw.dog/privacy/` |
| **Terms of Service URL**| Live HTTPS URL | `https://goldenpaw.dog/terms/` |
| **Official Website / PWA** | Live HTTPS URL | `https://goldenpaw.dog/` |

---

## 🥧 Part 1: Publishing on Appy Pie

Appy Pie offers two main ways to distribute apps:
1. **Appy Pie App Market**: Hosting your app in Appy Pie's open developer marketplace.
2. **Appy Pie Publishing Assistance**: Appy Pie concierge services to submit to Google Play and Apple App Store on your behalf.

### Step-by-Step Submission to Appy Pie:

1. **Sign in to Appy Pie**:
   - Go to [Appy Pie](https://www.appypie.com/) and log in (or create a developer account).
   - Navigate to the **Developer Dashboard** or **App Market** section.

2. **Create / Submit App Listing**:
   - Click **Submit App** / **Add New Listing**.
   - Select **Android** (or **PWA / Web App** if submitting the web version).

3. **Fill in App Details**:
   - **App Name**: `Golden Paw`
   - **Tagline / Short Description**: 
     > `Raise a virtual Shiba Inu pet and share your real dog. 18+. Just for fun.`
   - **Category**: Select `Entertainment` or `Casual / Simulation Games` (not `Finance`: Golden Paw is a game).
   - **Content Rating**: Adults only, 18+ (Golden Paw is for players aged 18 and over).
   - **Tags / Keywords**: `shiba inu, virtual pet, dog, dog photos, dog lovers, pet game`
   - **Full Description**: Paste the content of [`fastlane/metadata/android/en-US/full_description.txt`](fastlane/metadata/android/en-US/full_description.txt).

4. **Upload Graphics & Media**:
   - **App Icon**: Upload [`fastlane/metadata/android/en-US/images/icon.png`](fastlane/metadata/android/en-US/images/icon.png) (512x512).
   - **Feature Banner / Graphic**: Upload [`fastlane/metadata/android/en-US/images/featureGraphic.png`](fastlane/metadata/android/en-US/images/featureGraphic.png) (1024x500).

5. **Provide URLs & Binaries**:
   - **Package File (APK)**: Upload `golden-paw.apk` (or provide the direct link `https://goldenpaw.dog/golden-paw.apk`).
   - **Privacy Policy**: `https://goldenpaw.dog/privacy/`
   - **Terms of Service**: `https://goldenpaw.dog/terms/`
   - **Website**: `https://goldenpaw.dog/`

6. **Submit for Review**:
   - Review all fields and click **Submit**. Appy Pie reviews submissions typically within 24–48 hours.

---

## 🚀 Summary Checklist

- [x] App Icon generated (512×512 PNG)
- [x] Feature Banner generated (1024×500 PNG)
- [x] Fastlane Store Text prepared (Title, Short Description, Full Description)
- [x] Open-source MIT License added
- [x] GitHub Actions automated APK release workflow configured (`.github/workflows/release-apk.yml`)
- [x] Privacy Policy & Terms URLs active on `https://goldenpaw.dog/`
