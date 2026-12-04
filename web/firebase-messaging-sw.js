/* Placeholder service worker for web push.
 * Foreground messages work from the Flutter app once dart-defines are set.
 * Background web push needs this file filled in with the same Firebase web app
 * config (it is not committed with real keys). Leave the fields empty to no-op.
 */
importScripts('https://www.gstatic.com/firebasejs/11.6.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/11.6.0/firebase-messaging-compat.js');

const firebaseConfig = {
  apiKey: '',
  appId: '',
  messagingSenderId: '',
  projectId: '',
};

if (firebaseConfig.apiKey && firebaseConfig.projectId && firebaseConfig.appId) {
  firebase.initializeApp(firebaseConfig);
  firebase.messaging();
}
