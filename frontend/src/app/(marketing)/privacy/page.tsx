import type { Metadata } from "next";
import Link from "next/link";

import LegalPage from "@/components/legal/LegalPage";
import { appName, contactEmail } from "@/lib/site";

export const metadata: Metadata = {
  title: "Privacy policy · AURA FIT AI",
  description: "What AURA FIT AI keeps about you, why, and how to delete it.",
};

// What the app sends is listed in docs/data-map.md, and a test in the app
// (app/test/core/privacy_words_test.dart) looks for the words here.
export default function PrivacyPage() {
  return (
    <LegalPage
      title="Privacy policy"
      intro={`${appName} keeps only what it needs to work out your targets and log your food. It never sells your data and shows no ads.`}
    >
      <h2>Who we are</h2>
      <p>
        {appName} is an Android app made by an independent developer in
        India. For anything about your data, write to{" "}
        <a href={`mailto:${contactEmail}`}>{contactEmail}</a>.
      </p>

      <h2>What we keep</h2>
      <p>
        You can use {appName} without an account. Then what you enter stays on
        your phone. With an account, a copy of it is kept on our server:
      </p>
      <ul>
        <li>
          <strong>Your account:</strong> your email address, and your password
          if you made one, scrambled so that nobody can read it. If you sign
          in with Google, Google also shares your name, a link to your profile
          photo and an ID for your Google account. We use only the email and
          the ID, to sign you in.
        </li>
        <li>
          <strong>Your profile:</strong> birth date, sex, height, activity
          level and diet type, which the app needs to work out your targets.
        </li>
        <li>
          <strong>Your targets:</strong> your goal, the weight you started
          from and the weight you want, and the calories, protein, carbs, fat,
          water and steps to aim for each day, with how they were worked out
          and when they changed.
        </li>
        <li>
          <strong>Your weigh-ins:</strong> the weights you enter, and the day
          of each.
        </li>
        <li>
          <strong>Your food:</strong> everything you log (the dish, portion,
          oil level, calories and macros, when you ate it and how you added
          it), and the meals you save to log again.
        </li>
        <li>
          <strong>Water and steps:</strong>{" "}
          the water you drink and the steps you take each day. Steps are the
          ones you type, and your phone&apos;s own count if you let it count.
        </li>
        <li>
          <strong>Your training plan:</strong> where you train, how
          experienced you are, how many days a week, and the changes you make
          to your plan.
        </li>
        <li>
          <strong>Your workouts:</strong> each workout you finish, with its
          exercises, sets, reps and weights, when you did it and how long it
          took.
        </li>
        <li>
          <strong>AI use:</strong> how many meals AI read for you each day,
          and for each one whether it worked, how long it took and what it
          cost. Never the words.
        </li>
        <li>
          <strong>Server logs:</strong> each time the app talks to our
          server, it notes the time, your IP address and the rough place that
          points to, such as a city, the kind of app, and which account it
          was. That helps to keep the service running and stop misuse.
        </li>
      </ul>
      <p>With an account or without one:</p>
      <ul>
        <li>
          <strong>Crash reports</strong>, unless you turn them off: where the
          app failed, the type of error, the phone model, Android version, app
          version and a random ID for the install. Never your meals, email or
          anything you typed.
        </li>
      </ul>
      <p>
        We don&apos;t collect your contacts, photos, voice, exact location or
        anything from other apps.
      </p>

      <h2>Why we keep it</h2>
      <ul>
        <li>To work out safe daily targets and show how they were calculated.</li>
        <li>To plan your workouts and show how you&apos;re getting on.</li>
        <li>To keep your logs on every phone you sign in on.</li>
        <li>To limit daily AI use, so the service stays fast and affordable.</li>
        <li>To find and fix crashes.</li>
      </ul>
      <p>
        You agree to this when you create an account, under India&apos;s
        Digital Personal Data Protection Act, 2023. You can withdraw that
        consent at any time by deleting your account.
      </p>

      <h2>Where it goes</h2>
      <ul>
        <li>
          <strong>Your phone</strong> holds your data first, so the app works
          offline. Signing out removes it from the phone.
        </li>
        <li>
          <strong>Supabase</strong> stores your account and a copy of your
          data on servers in Mumbai, India, and keeps the server logs.
        </li>
        <li>
          <strong>Google Gemini</strong>{" "}
          reads a meal you type or say, to turn it into foods and portions. We
          send only the words of that meal, never your name or email, and we
          don&apos;t store them. For now we use Gemini&apos;s free service:
          Google may use the words to improve its products, and people there
          may read them, so type only what you ate and nothing private. Google
          isn&apos;t told whose words they are, so it may still have them
          after you delete your account. It also keeps them for 55 days to
          check for misuse.
        </li>
        <li>
          <strong>Firebase Crashlytics</strong> (Google) receives crash
          reports and keeps them for 90 days.
        </li>
        <li>
          <strong>Our email service</strong> sends your sign-in codes.
        </li>
      </ul>
      <p>
        Except for what Google may do with the words of a meal, these
        companies process data only to run {appName}. Google&apos;s services
        and the server logs may be outside India. We never sell or rent your
        data, and never share it for advertising.
      </p>

      <h2>When you speak a meal</h2>
      <p>
        The mic opens your phone&apos;s own speech app, which is Google&apos;s
        on most phones. That app hears you, and may send the sound to its
        maker to turn it into words. The maker&apos;s own privacy policy
        covers that. {appName} never gets the sound and has no permission to
        use your microphone. It gets only the words, and Gemini reads them
        like a meal you type.
      </p>

      <h2>What you can choose</h2>
      <ul>
        <li>
          <strong>An account.</strong> Without one, what you enter stays on
          your phone.
        </li>
        <li>
          <strong>AI and the mic.</strong> Search the food list or use quick
          add instead, and no words or sound go anywhere.
        </li>
        <li>
          <strong>Step counting.</strong>{" "}
          It starts when you tap Count my steps and allow it, and stops when
          you take that back in your phone&apos;s settings. Android 8 and 9
          don&apos;t ask, so there it counts from the start.
        </li>
        <li>
          <strong>Crash reports.</strong> Account sheet, Send crash reports.
        </li>
      </ul>

      <h2>How long we keep it</h2>
      <p>
        As long as you have an account. Something you delete in the app, such
        as a meal or a workout, goes from all your phones. The server keeps
        it, marked as deleted, so that every phone hears of it, until you
        delete your account.
      </p>
      <p>
        When you delete your account, everything in it is deleted from our
        database at once. Server logs and any backups of the database are
        kept for no more than 7 days, so it&apos;s gone from them within a
        week. Crash reports have no link to your account and are deleted
        after 90 days.
      </p>

      <h2>Your rights</h2>
      <ul>
        <li>
          <strong>See your data:</strong> the app exports your profile,
          targets, logs and workouts as JSON and CSV files (account sheet,
          Export my data). Write to us for anything else.
        </li>
        <li>
          <strong>Correct it:</strong> edit your details, targets and logs in
          the app.
        </li>
        <li>
          <strong>Delete it:</strong> delete your account in the app, or{" "}
          <Link href="/delete-account/">ask us to</Link>.
        </li>
        <li>
          <strong>Complain:</strong> write to{" "}
          <a href={`mailto:${contactEmail}`}>{contactEmail}</a>. We reply
          within 30 days. If you&apos;re not satisfied, you can go to the Data
          Protection Board of India.
        </li>
      </ul>

      <h2>Children</h2>
      <p>
        {appName}{" "}
        is for adults aged 18 and over. We don&apos;t knowingly keep data
        about anyone younger; if you think we do, write to us and we will
        delete it.
      </p>

      <h2>Health</h2>
      <p>
        {appName} gives general nutrition estimates, not medical advice. Talk
        to a doctor or a registered dietitian before changing your diet,
        especially if you are pregnant or have a medical condition.
      </p>

      <h2>Security</h2>
      <p>
        Data travels encrypted, and each account can reach only its own rows
        on the server. No system is perfectly secure; if a breach ever
        affects your data, we will tell you and the Data Protection Board as
        the law requires.
      </p>

      <h2>Changes</h2>
      <p>
        If this policy changes, the date at the top changes too. For a big
        change, we will tell you in the app first.
      </p>
    </LegalPage>
  );
}
