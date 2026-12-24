# Play Console answers: Data safety, health apps, account deletion

Drafted from the code as of 2026-12-24 (D-122). Check them again if a feature changes. These are not legal advice.

## Data safety: overview

| Question | Answer |
|---|---|
| Does your app collect or share any of the required user data types? | Yes |
| Is all of the user data collected by your app encrypted in transit? | Yes (HTTPS to Supabase and Google) |
| Do you provide a way for users to request that their data is deleted? | Yes, in the app and by email: https://questfit.aryansrivastava.dev/delete-account |

**Sharing.** Answer "not shared" for everything. Supabase, Google (Gemini) and the OpenAI-compatible provider process data only on our behalf, and Play does not count that as sharing ("service providers"). No ads, no analytics, nothing sold.

## Data types collected

| Play category › type | What it is in QuestFit | Required / optional | Purposes |
|---|---|---|---|
| Personal info › Name | From Google sign-in | Required | App functionality, Account management |
| Personal info › Email address | From Google sign-in | Required | Account management, Developer communications |
| Personal info › User IDs | Google account id, QuestFit account id | Required | App functionality, Account management |
| Personal info › Other info | Date of birth, sex | Required | App functionality (targets) |
| Health and fitness › Health info | Height, weight, meals and nutrition, water, sleep | Required | App functionality |
| Health and fitness › Fitness info | Workouts; steps, active calories, workouts and distance from Health Connect | Optional | App functionality |
| Photos and videos › Photos | Meal photos, profile photo | Optional | App functionality |
| Financial info › Purchase history | Play purchase token, plan, expiry | Optional (Pro only) | App functionality |
| App activity › Other user-generated content | Text typed or dictated for meals and workouts | Optional | App functionality |

**Ephemeral processing:** "No" for all types; the data is stored.

**Not collected:**
- location and contacts;
- messages, calendar and files;
- audio: speech is turned into text by Android's own recognizer, and the app receives only text;
- device or other IDs;
- web history;
- crash logs and diagnostics.

## Health apps declaration (Policy › App content › Health apps)

**Features:** select "Fitness / activity tracking", "Nutrition and weight management" and "Sleep tracking" (sleep is read from Health Connect).

**Health Connect permissions** (read only, no write):

| Permission | Why |
|---|---|
| READ_STEPS | Show steps on the Body screen |
| READ_ACTIVE_CALORIES_BURNED | Show active calories (never changes the calorie target) |
| READ_SLEEP | Show sleep and use it in progress summaries |
| READ_EXERCISE | Show workouts from watches and other apps |
| READ_DISTANCE | Show workout distance |

**Disclaimer:** QuestFit is not a medical device and gives estimates only. The app shows "Estimates, not medical advice."

**Limited Use:** the privacy policy includes the Health Connect Limited Use sentence.

## Account deletion (Policy › App content › Data deletion)

| Field | Answer |
|---|---|
| Delete account URL | https://questfit.aryansrivastava.dev/delete-account |
| Can users delete data without deleting the account? | Yes: individual meals (with their photos), workouts and other logs can be deleted in the app |

## Placeholders to fill before publishing the policy pages

- **Developer:** Aryan Srivastava, done
- **Supabase project region:** London (eu-west-2), done
- **OpenAI-compatible provider:** Groq, done (inputs not kept except temporary logs up to 30 days, no training, per console.groq.com/docs/your-data). Turn on Zero Data Retention in Groq's Data Controls to drop the logs too, then remove that clause from privacy.md. When Gemini moves to a paid key, remove the free-tier sentence.
- **Effective date**
