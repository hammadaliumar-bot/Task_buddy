TASK BUDDY - SETUP (Flutter 3.22 ya naya)

1) Naya project banayein:
     flutter create --org com.beyondgnosis --project-name task_buddy task_buddy
   Phir is zip ke andar ka "lib" folder aur "pubspec.yaml" us project mein copy karke purane wale replace kar dein.
     flutter pub get

2) android/app/build.gradle (ya build.gradle.kts) mein:
   - android { compileOptions { coreLibraryDesugaringEnabled true } }
     (kts mein: isCoreLibraryDesugaringEnabled = true)
   - defaultConfig mein minSdkVersion 21 (ya flutter.minSdkVersion) aur compileSdk 34 ya zyada
   - dependencies { coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4' }
     (kts: coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4"))

3) android/app/src/main/AndroidManifest.xml mein <application> se PEHLE (manifest ke andar):
   <uses-permission android:name="android.permission.INTERNET"/>
   <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
   <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
   <uses-permission android:name="android.permission.VIBRATE"/>
   <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>
   <uses-permission android:name="android.permission.RECORD_AUDIO"/>
   <queries>
     <intent><action android:name="android.speech.RecognitionService"/></intent>
   </queries>

   <application> ke ANDAR (activity ke baad):
   <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>
   <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
     <intent-filter>
       <action android:name="android.intent.action.BOOT_COMPLETED"/>
       <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
       <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
       <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
     </intent-filter>
   </receiver>

4) APK banayein:
     flutter build apk --release
   File yahan milegi: build/app/outputs/flutter-apk/app-release.apk

5) App kholein > Settings: Gemini API key daalein, check-in ka waqt chunein (default 11:00 AM).
   Phone Settings mein app ko Battery "Unrestricted" aur "Alarms & reminders" ki ijazat dein.
