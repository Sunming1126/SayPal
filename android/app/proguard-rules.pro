# The RTC SDK probes for the optional Honor ear-monitor service.
-dontwarn com.hihonor.android.magicx.media.audio.interfaces.AudioFeaturesKit
-dontwarn com.hihonor.android.magicx.media.audio.interfaces.HnAudioClient$ServiceType
-dontwarn com.hihonor.android.magicx.media.audio.interfaces.HnAudioClient
-dontwarn com.hihonor.android.magicx.media.audio.interfaces.HnEarReturnClient$ParameName
-dontwarn com.hihonor.android.magicx.media.audio.interfaces.HnEarReturnClient
-dontwarn com.hihonor.android.magicx.media.audio.interfaces.IAudioServiceCallback

# FastJSON adapters for desktop and third-party types absent in this app.
-dontwarn java.awt.Color
-dontwarn java.awt.Font
-dontwarn java.awt.Point
-dontwarn java.awt.Rectangle
-dontwarn javax.money.CurrencyUnit
-dontwarn javax.money.Monetary
-dontwarn org.javamoney.moneta.Money
-dontwarn org.joda.time.DateTime
-dontwarn org.joda.time.DateTimeZone
-dontwarn org.joda.time.Duration
-dontwarn org.joda.time.Instant
-dontwarn org.joda.time.LocalDate
-dontwarn org.joda.time.LocalDateTime
-dontwarn org.joda.time.LocalTime
-dontwarn org.joda.time.Period
-dontwarn org.joda.time.ReadablePartial
-dontwarn org.joda.time.format.DateTimeFormat
-dontwarn org.joda.time.format.DateTimeFormatter
-dontwarn springfox.documentation.spring.web.json.Json
