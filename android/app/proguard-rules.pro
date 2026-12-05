# R8 stripped Room's generated WorkDatabase_Impl (WorkManager is pulled in by the ads SDK): release build crashed at launch.
-keep class androidx.work.** { *; }
-keep class * extends androidx.room.RoomDatabase { *; }
-keep class androidx.room.** { *; }
-dontwarn androidx.work.**
