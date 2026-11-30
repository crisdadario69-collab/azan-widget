package ir.azanwidget

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent

object Sched {
    private const val PERIODIC = 1
    const val REVERT = 2
    const val TICK = 3
    private const val NOW = 4

    private fun js(ctx: Context) = ctx.getSystemService(JobScheduler::class.java)
    private fun builder(ctx: Context, id: Int) =
        JobInfo.Builder(id, ComponentName(ctx, UpdateJob::class.java))

    /** Weather + location + table check every 30 minutes (when online). */
    fun ensurePeriodic(ctx: Context) {
        val s = js(ctx) ?: return
        if (s.getPendingJob(PERIODIC) != null) return
        s.schedule(
            builder(ctx, PERIODIC)
                .setPeriodic(30 * 60_000L)
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                .setPersisted(true)
                .build()
        )
    }

    fun refreshNow(ctx: Context) {
        js(ctx)?.schedule(
            builder(ctx, NOW).setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY).build()
        )
    }

    /** Back to the simple view 30 s after opening the detailed one. */
    fun revert(ctx: Context) {
        js(ctx)?.schedule(
            builder(ctx, REVERT).setMinimumLatency(30_000L).setOverrideDeadline(31_000L).build()
        )
    }

    fun cancelRevert(ctx: Context) {
        js(ctx)?.cancel(REVERT)
    }

    /** Redraw when the next prayer time passes (or the date changes). */
    fun tick(ctx: Context, atMs: Long) {
        val delay = (atMs - System.currentTimeMillis()).coerceAtLeast(15_000L)
        js(ctx)?.schedule(
            builder(ctx, TICK).setMinimumLatency(delay).setOverrideDeadline(delay + 60_000L).build()
        )
    }

    fun cancelAll(ctx: Context) {
        js(ctx)?.cancelAll()
    }
}

class UpdateJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        when (params.jobId) {
            Sched.REVERT -> {
                Prefs.setDetailed(this, false)
                WidgetProvider.updateAll(this)
                return false
            }
            Sched.TICK -> {
                WidgetProvider.updateAll(this)
                return false
            }
            else -> {
                val ctx = applicationContext
                Thread {
                    try {
                        Work.refresh(ctx)
                    } catch (e: Throwable) {
                        // keep showing stored data
                    }
                    try {
                        WidgetProvider.updateAll(ctx)
                    } catch (e: Throwable) {
                    }
                    jobFinished(params, false)
                }.start()
                return true
            }
        }
    }

    override fun onStopJob(params: JobParameters): Boolean = false
}

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        Sched.ensurePeriodic(ctx)
        WidgetProvider.updateAll(ctx)
    }
}
