package dev.aryansrivastava.questfit

import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.ColorFilter
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalSize
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.LinearProgressIndicator
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.appWidgetBackground
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.currentState
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxHeight
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.width
import androidx.glance.semantics.contentDescription
import androidx.glance.semantics.semantics
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import es.antonborri.home_widget.HomeWidgetGlanceState
import es.antonborri.home_widget.HomeWidgetGlanceStateDefinition
import es.antonborri.home_widget.HomeWidgetGlanceWidgetReceiver
import es.antonborri.home_widget.actionStartActivity
import java.time.LocalDate
import java.time.YearMonth
import java.time.ZoneId
import java.time.format.TextStyle as JTextStyle
import java.util.Date
import java.util.Locale

// Home-screen widgets (D-114, D-115). The app pushes today's numbers (lib/features/widgets);
// these only draw them. A tap opens an allow-listed screen; nothing here writes data.

private val TEXT = ColorProvider(Color.White)
private val SECONDARY = ColorProvider(Color(0xFFB9B3E6))
private val LAVENDER = ColorProvider(Color(0xFFD4ADFC))
private val TRACK = ColorProvider(Color(0xFF26307F))

/** What the app last pushed, and whether it is still today's. */
internal class Data(p: SharedPreferences) {
  val zone: ZoneId = runCatching { ZoneId.of(p.getString("zone", "UTC")) }.getOrDefault(ZoneId.of("UTC"))
  val signedIn = p.getBoolean("signed_in", false)
  val fresh: Boolean = signedIn && try {
    LocalDate.now(ZoneId.of(p.getString("zone", "UTC"))).toString() == p.getString("day", null)
  } catch (_: Exception) {
    false
  }
  val protein = p.getInt("protein", 0)
  val proteinTarget = p.getInt("protein_target", 0)
  val waterMl = p.getInt("water_ml", 0)
  val waterTarget = p.getInt("water_target", 0)
  val streak = p.getInt("streak", 0)
  // One meal per line, newest first: "epoch millis|item names".
  val meals = p.getString("meals", "")!!.lines().filter { it.isNotBlank() }.map {
    it.substringBefore('|').toLongOrNull() to it.substringAfter('|')
  }
  val month: YearMonth? = p.getString("month", null)?.let { runCatching { YearMonth.parse(it) }.getOrNull() }
  val trained = p.getString("trained", "")!!.split(',').mapNotNull { it.toIntOrNull() }.toSet()
}

private fun litres(ml: Int) = String.format(Locale.getDefault(), "%.1f L", ml / 1000.0)

private fun open(context: Context, route: String) =
    actionStartActivity<MainActivity>(context, Uri.parse("questfit://app$route"))

@Composable
private fun Card(context: Context, route: String, label: String, content: @Composable () -> Unit) {
  Box(
      modifier = GlanceModifier.fillMaxSize()
          .appWidgetBackground()
          .background(ImageProvider(R.drawable.widget_bg))
          .padding(14.dp)
          .semantics { contentDescription = label }
          .clickable(open(context, route)),
  ) { content() }
}

@Composable
private fun Small(text: String, color: ColorProvider = SECONDARY) =
    Text(text, style = TextStyle(color = color, fontSize = 13.sp), maxLines = 1)

@Composable
private fun Big(text: String) =
    Text(text, style = TextStyle(color = TEXT, fontSize = 24.sp, fontWeight = FontWeight.Bold), maxLines = 1)

/** Signed out, or yesterday's numbers: say so instead of showing old figures. */
@Composable
private fun NotFresh(d: Data) {
  Column(modifier = GlanceModifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
    Text("QuestFit", style = TextStyle(color = TEXT, fontSize = 15.sp, fontWeight = FontWeight.Medium))
    Small(if (d.signedIn) "Open QuestFit to update" else "Sign in to QuestFit")
  }
}

abstract class QuestFitWidget : GlanceAppWidget() {
  override val stateDefinition = HomeWidgetGlanceStateDefinition()
  override val sizeMode: SizeMode = SizeMode.Exact

  override suspend fun provideGlance(context: Context, id: GlanceId) {
    provideContent { Draw(context, Data(currentState<HomeWidgetGlanceState>().preferences)) }
  }

  @Composable
  internal abstract fun Draw(context: Context, d: Data)
}

class QuickLogWidget : QuestFitWidget() {
  @Composable
  override fun Draw(context: Context, d: Data) {
    val size = LocalSize.current
    val labels = size.width >= 150.dp
    val tall = size.height >= 110.dp
    Box(
        modifier = GlanceModifier.fillMaxSize()
            .appWidgetBackground()
            .background(ImageProvider(R.drawable.widget_bg))
            .padding(8.dp),
    ) {
      @Composable
      fun Button(modifier: GlanceModifier, icon: Int, label: String, route: String) {
        val content = @Composable {
          Image(
              ImageProvider(icon), null,
              modifier = GlanceModifier.size(if (tall) 32.dp else 24.dp),
              colorFilter = ColorFilter.tint(LAVENDER),
          )
          if (labels) {
            if (tall) Spacer(GlanceModifier.height(6.dp)) else Spacer(GlanceModifier.width(8.dp))
            Text(label, style = TextStyle(color = TEXT, fontSize = 15.sp, fontWeight = FontWeight.Medium), maxLines = 1)
          }
        }
        val m = modifier.background(ImageProvider(R.drawable.widget_button))
            .semantics { contentDescription = "Log ${label.lowercase()}" }
            .clickable(open(context, route))
        if (tall) {
          Column(m, verticalAlignment = Alignment.CenterVertically, horizontalAlignment = Alignment.CenterHorizontally) { content() }
        } else {
          Row(m, verticalAlignment = Alignment.CenterVertically, horizontalAlignment = Alignment.CenterHorizontally) { content() }
        }
      }
      // 1x1 stacks the two buttons when it is taller than wide; every other size puts them side by side.
      if (size.height > size.width * 1.2f) {
        Column(GlanceModifier.fillMaxSize()) {
          Button(GlanceModifier.defaultWeight().fillMaxWidth(), R.drawable.ic_widget_workout, "Workout", "/log-workout")
          Spacer(GlanceModifier.height(6.dp))
          Button(GlanceModifier.defaultWeight().fillMaxWidth(), R.drawable.ic_widget_food, "Food", "/log-food")
        }
      } else {
        Row(GlanceModifier.fillMaxSize()) {
          Button(GlanceModifier.defaultWeight().fillMaxHeight(), R.drawable.ic_widget_workout, "Workout", "/log-workout")
          Spacer(GlanceModifier.width(6.dp))
          Button(GlanceModifier.defaultWeight().fillMaxHeight(), R.drawable.ic_widget_food, "Food", "/log-food")
        }
      }
    }
  }
}

class WaterWidget : QuestFitWidget() {
  @Composable
  override fun Draw(context: Context, d: Data) {
    val label = if (d.fresh) "Water today ${litres(d.waterMl)} of ${litres(d.waterTarget)}. Open Body" else "QuestFit water"
    Card(context, "/body", label) {
      if (!d.fresh) return@Card NotFresh(d)
      val progress = if (d.waterTarget > 0) (d.waterMl.toFloat() / d.waterTarget).coerceIn(0f, 1f) else 0f
      Column(GlanceModifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
        if (LocalSize.current.height < 100.dp) {
          // 2x1: one line, then the bar.
          Row(GlanceModifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Text("Water", style = TextStyle(color = SECONDARY, fontSize = 13.sp), modifier = GlanceModifier.defaultWeight(), maxLines = 1)
            Text("${litres(d.waterMl).removeSuffix(" L")} / ${litres(d.waterTarget)}", style = TextStyle(color = TEXT, fontSize = 15.sp, fontWeight = FontWeight.Bold), maxLines = 1)
          }
        } else {
          Small("Water")
          Big(litres(d.waterMl))
          Small("of ${litres(d.waterTarget)}")
        }
        Spacer(GlanceModifier.height(8.dp))
        LinearProgressIndicator(progress = progress, modifier = GlanceModifier.fillMaxWidth().height(6.dp), color = LAVENDER, backgroundColor = TRACK)
      }
    }
  }
}

class TodayWidget : QuestFitWidget() {
  @Composable
  override fun Draw(context: Context, d: Data) {
    val streak = if (d.streak == 1) "1 day" else "${d.streak} days"
    val label = if (d.fresh) {
      "Today. Protein ${d.protein} of ${d.proteinTarget} grams. Water ${litres(d.waterMl)} of ${litres(d.waterTarget)}. Streak $streak"
    } else "QuestFit today"
    Card(context, "/home", label) {
      if (!d.fresh) return@Card NotFresh(d)
      @Composable
      fun Line(name: String, value: String) = Row(GlanceModifier.fillMaxWidth().padding(vertical = 3.dp)) {
        Text(name, style = TextStyle(color = SECONDARY, fontSize = 14.sp), modifier = GlanceModifier.defaultWeight(), maxLines = 1)
        Text(value, style = TextStyle(color = TEXT, fontSize = 14.sp, fontWeight = FontWeight.Medium), maxLines = 1)
      }
      Column(GlanceModifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
        Text("Today", style = TextStyle(color = LAVENDER, fontSize = 13.sp, fontWeight = FontWeight.Medium))
        Spacer(GlanceModifier.height(4.dp))
        Line("Protein", "${d.protein} / ${d.proteinTarget} g")
        Line("Water", "${litres(d.waterMl).removeSuffix(" L")} / ${litres(d.waterTarget)}")
        Line("Streak", streak)
      }
    }
  }
}

class MealsWidget : QuestFitWidget() {
  @Composable
  override fun Draw(context: Context, d: Data) {
    val time = android.text.format.DateFormat.getTimeFormat(context)
    val label = if (d.fresh) {
      "Meals today: ${if (d.meals.isEmpty()) "none yet" else d.meals.joinToString(". ") { it.second }}. Add a meal"
    } else "QuestFit meals"
    Card(context, "/log-food", label) {
      if (!d.fresh) return@Card NotFresh(d)
      val rows = ((LocalSize.current.height - 70.dp) / 22.dp).toInt().coerceIn(0, 4)
      Column(GlanceModifier.fillMaxSize()) {
        Row(GlanceModifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
          Text("Meals today", style = TextStyle(color = LAVENDER, fontSize = 13.sp, fontWeight = FontWeight.Medium), modifier = GlanceModifier.defaultWeight(), maxLines = 1)
          Row(
              GlanceModifier.background(ImageProvider(R.drawable.widget_button)).padding(horizontal = 10.dp, vertical = 6.dp),
              verticalAlignment = Alignment.CenterVertically,
          ) {
            Image(ImageProvider(R.drawable.ic_widget_food), null, modifier = GlanceModifier.size(16.dp), colorFilter = ColorFilter.tint(LAVENDER))
            Spacer(GlanceModifier.width(6.dp))
            Text("Add meal", style = TextStyle(color = TEXT, fontSize = 13.sp, fontWeight = FontWeight.Medium), maxLines = 1)
          }
        }
        Spacer(GlanceModifier.height(8.dp))
        if (d.meals.isEmpty()) Small("Nothing logged yet today")
        for ((at, names) in d.meals.take(rows)) {
          Row(GlanceModifier.fillMaxWidth().padding(vertical = 2.dp)) {
            Text(at?.let { time.format(Date(it)) } ?: "", style = TextStyle(color = SECONDARY, fontSize = 13.sp), maxLines = 1)
            Spacer(GlanceModifier.width(10.dp))
            Text(names, style = TextStyle(color = TEXT, fontSize = 13.sp), modifier = GlanceModifier.defaultWeight(), maxLines = 1)
          }
        }
      }
    }
  }
}

/** This month, Monday first; days with a workout are filled, today has a ring. */
class CalendarWidget : QuestFitWidget() {
  @Composable
  override fun Draw(context: Context, d: Data) {
    val month = d.month
    val label = if (d.fresh && month != null) {
      "${month.month.getDisplayName(JTextStyle.FULL, Locale.getDefault())}: worked out on ${d.trained.size} days. Open Progress"
    } else "QuestFit workout calendar"
    Card(context, "/progress", label) {
      if (!d.fresh || month == null) return@Card NotFresh(d)
      val today = LocalDate.now(d.zone) // the profile's zone, like the workout days
      val lead = month.atDay(1).dayOfWeek.value - 1 // blanks before the 1st
      val weeks = (lead + month.lengthOfMonth() + 6) / 7
      val cell = ((LocalSize.current.height - 66.dp) / (weeks + 1)).coerceIn(14.dp, 40.dp)
      Column(GlanceModifier.fillMaxSize()) {
        Row(GlanceModifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
          Text(
              month.month.getDisplayName(JTextStyle.FULL, Locale.getDefault()),
              style = TextStyle(color = TEXT, fontSize = 15.sp, fontWeight = FontWeight.Bold),
              modifier = GlanceModifier.defaultWeight(), maxLines = 1,
          )
          Small(if (d.trained.size == 1) "1 workout day" else "${d.trained.size} workout days", LAVENDER)
        }
        Spacer(GlanceModifier.height(6.dp))
        Row(GlanceModifier.fillMaxWidth()) {
          for (w in listOf("M", "T", "W", "T", "F", "S", "S")) {
            Box(GlanceModifier.defaultWeight().height(cell), contentAlignment = Alignment.Center) {
              Text(w, style = TextStyle(color = SECONDARY, fontSize = 11.sp))
            }
          }
        }
        for (week in 0 until weeks) {
          Row(GlanceModifier.fillMaxWidth()) {
            for (col in 0 until 7) {
              val day = week * 7 + col - lead + 1
              Box(GlanceModifier.defaultWeight().height(cell), contentAlignment = Alignment.Center) {
                if (day in 1..month.lengthOfMonth()) {
                  val on = day in d.trained
                  val isToday = month == YearMonth.from(today) && day == today.dayOfMonth
                  val bg = when {
                    on -> R.drawable.widget_day_on
                    isToday -> R.drawable.widget_day_today
                    else -> null
                  }
                  Box(
                      (if (bg != null) GlanceModifier.background(ImageProvider(bg)) else GlanceModifier).size(cell - 4.dp),
                      contentAlignment = Alignment.Center,
                  ) {
                    Text(
                        "$day",
                        style = TextStyle(
                            color = if (on) ColorProvider(Color(0xFF0C134F)) else TEXT,
                            fontSize = 11.sp,
                            fontWeight = if (on || isToday) FontWeight.Bold else FontWeight.Normal,
                        ),
                    )
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}

class QuickLogWidgetReceiver : HomeWidgetGlanceWidgetReceiver<QuickLogWidget>() {
  override val glanceAppWidget = QuickLogWidget()
}

class WaterWidgetReceiver : HomeWidgetGlanceWidgetReceiver<WaterWidget>() {
  override val glanceAppWidget = WaterWidget()
}

class TodayWidgetReceiver : HomeWidgetGlanceWidgetReceiver<TodayWidget>() {
  override val glanceAppWidget = TodayWidget()
}

class MealsWidgetReceiver : HomeWidgetGlanceWidgetReceiver<MealsWidget>() {
  override val glanceAppWidget = MealsWidget()
}

class CalendarWidgetReceiver : HomeWidgetGlanceWidgetReceiver<CalendarWidget>() {
  override val glanceAppWidget = CalendarWidget()
}
