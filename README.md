# Vyrel for iPhone

SwiftUI port of the Vyrel desktop music player. GitHub builds an unsigned `.ipa` for you.

1. Create a new GitHub repository and upload everything in this folder (keep the `.github` folder).
2. Open the **Actions** tab. The build starts by itself (or press "Run workflow").
3. When it is green, open the run and download the **Vyrel-ipa** artifact. If it is red, download **build-log**.
4. Sideload `Vyrel.ipa` (AltStore, Sideloadly, TrollStore ...). The IPA is unsigned.

The first account you create becomes the admin and can add songs.

**Share to PC** (Library tab): put the PC on the same Wi-Fi as the phone, then type the address shown on the phone into the PC's browser.

**Share the app** (Library tab): sends this app as an `.ipa` to another iPhone, which needs a sideloading tool to install it. To share with Android, add the Android `.apk` on the same screen.
