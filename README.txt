FORMIDABLE WORKSPACE: UPLOAD GUIDE (about 10 minutes)

WHAT THIS IS
index.html is the whole finished app in ONE file. It replaces the old index.html. Nothing else is required to run it.

1. GITHUB
   a. Open your repository, click the old index.html, click the pencil icon, select all, delete, and paste in the new
      index.html. (Or: Add file > Upload files > drag the new index.html in and commit. It replaces the old one.)
   b. Also upload manifest.webmanifest and the 5 .png files (app icons). Keep ft-monogram-red.svg where it is.
   c. Vercel redeploys by itself in about a minute.
   Tell Salmeen first: this file replaces his. If he has unsaved changes, merge them in before you commit.

2. SUPABASE (SQL Editor)
   a. Paste all of schema-r1.sql and press Run. It sets up plans, the 7-day trial, access codes, cohorts and coaches.
   b. Run: select policyname, cmd, qual from pg_policies where tablename = 'journal_workspaces';
      Delete any policy whose qual is just true.
   c. Authentication, Users: delete trader@formidabletrading.cloud (the old shared demo account).
   d. Authentication, URL Configuration: set Site URL to your live address and add it to Redirect URLs.
   e. Authentication, SMTP: connect hello@boldtrade.store so sign-up emails keep sending.

3. YOUR SETTINGS
   Open index.html, press Ctrl+F, search for  const CONFIG  and set checkoutUrl, whatsappNumber and the Core price.

4. RUN IT
   Examples to create the TFX cohort, make a coach, make tee-bundle codes and activate a paying customer are at the
   bottom of schema-r1.sql.
