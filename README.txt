CUTIE MEOW - UPGRADED ANDROID FRIENDSHIP PWA

CONTENTS
- index.html: full app
- manifest.webmanifest: installable app settings
- sw.js: offline cache
- icon-192.png and icon-512.png: app icons

FEATURES
- Nine editable friend cards with photos and names
- Local like counters
- Local chat notebook
- Friendship quote generator
- Choose and play an audio file from the phone
- Basic password screen lock
- PWA install and offline shell

IMPORTANT LIMITATIONS
This is a single-device prototype. Chat messages and likes are not synchronized
with other phones. The password is a basic client-side screen lock, not secure
authentication: someone with technical access to the website/browser can bypass it.
Do not use it to protect sensitive information. A real private multi-user chat,
accounts, and shared likes need a secure backend (for example Firebase or Supabase)
with authentication and database security rules.

INSTALL / TEST
1. Extract all files from the ZIP into one folder.
2. Open index.html in Acode and use Preview to test the basic page.
3. For installable PWA features, publish all files to an HTTPS host.
   GitHub Pages quick steps:
   a. Sign in at https://github.com and create a public repository called cutie-meow.
   b. Upload all five files into the repository root.
   c. Open Settings > Pages.
   d. Under Build and deployment, choose Deploy from a branch.
   e. Select branch main and folder /(root), then Save.
   f. Wait for the published HTTPS link.
4. Open the HTTPS link in Chrome on Android.
5. Use Chrome menu > Install app (or Add to Home screen).
6. Open the installed app. On first launch, create a local password.

USING THE FEATURES
- Friends: edit names, add/change photos, tap the heart counter.
- Chat: type a message and press Send. It is saved only on this device.
- Quotes: tap Another quote.
- Music: Choose music, select an audio file, then tap Play.
  Browsers require a user tap before audio playback.
- Lock: tap the lock icon to show the password screen.

DATA
Names, photos, likes, and chat are stored in browser local storage on this device.
Browser data clearing can erase them. Export/backup is not included in this prototype.
