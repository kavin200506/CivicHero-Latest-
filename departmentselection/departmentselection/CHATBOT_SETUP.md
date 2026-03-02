# CivicHero In-App Chatbot (Gemini)

The citizen app includes a **Help chatbot** powered by the **Gemini API**. It answers questions about the CivicHero app and general civic complaint topics.

## Enabling the chatbot

1. Get a **Gemini API key** from [Google AI Studio](https://aistudio.google.com/apikey) (or Google Cloud Console).
2. Add it to your `.env` file in the app root (same folder as `pubspec.yaml`):

   ```env
   GEMINI_API_KEY=your_gemini_api_key_here
   ```

   Alternatively you can use:

   ```env
   GOOGLE_GEMINI_API_KEY=your_gemini_api_key_here
   ```

3. Restart the app. The chat icon in the Home app bar will open the chatbot.

If no key is set, the chatbot screen still opens but shows a message that the chat is disabled and the input is disabled.

## Where to find the chatbot

- **Home screen** → tap the **chat bubble icon** in the app bar (next to logout).
- Or navigate to the `/chatbot` route if you use named routes.

## What the bot answers

- **App-related:** How to report an issue, check status, use the camera, view history, etc.
- **Civic complaints:** What they are, why reporting matters, types of issues (potholes, streetlights, drainage, garbage, water leaks), and how departments typically handle them.

The bot uses a fixed system instruction that describes CivicHero and civic complaints so answers stay relevant and accurate.

## Files

- `lib/services/gemini_chat_service.dart` – Gemini API calls and system prompt.
- `lib/screens/chatbot_screen.dart` – Chat UI (messages list + input).
- Home app bar and main routes – entry point and `/chatbot` route.

## API model

The app uses **Gemini 1.5 Flash** via the public REST endpoint:

`https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent`

No extra Flutter packages are required; the existing `http` and `flutter_dotenv` packages are used.
