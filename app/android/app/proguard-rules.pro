# Room (WorkManager'ın veritabanı; reklam SDK'sı kullanır): R8 üretilmiş *_Impl sınıflarını
# kaldırınca uygulama açılışta "Failed to create an instance of androidx.work.impl.WorkDatabase" ile çöküyordu.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }

# flutter_local_notifications zamanlanmış bildirimleri GSON ile saklar.
-keep class com.dexterous.** { *; }
-keep class com.google.gson.reflect.TypeToken
-keep class * extends com.google.gson.reflect.TypeToken
-keepattributes Signature
