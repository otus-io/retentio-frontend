package srs.app.retentio

import android.app.Notification
import android.app.NotificationManager
import android.app.Service
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.ArgumentMatchers.any
import org.mockito.ArgumentMatchers.anyInt
import org.mockito.Mockito.doThrow
import org.mockito.Mockito.spy
import org.mockito.Mockito.verify
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class DownloadServiceTest {
    private val reported = mutableListOf<Boolean>()

    @Before
    fun listen() {
        DownloadService.onRunning = { reported.add(it) }
    }

    @After
    fun forget() {
        DownloadService.onRunning = null
    }

    private fun create() = Robolectric.buildService(DownloadService::class.java).create().get()

    private fun assertRunsInForeground() {
        val service = create()

        assertEquals(Service.START_NOT_STICKY, service.onStartCommand(null, 0, 1))

        val notification: Notification? = shadowOf(service).lastForegroundNotification
        assertNotNull(notification)
        assertNotNull(notification!!.contentIntent)
        assertEquals(listOf(true), reported)
        assertNull(service.onBind(null))
    }

    @Test
    fun runsInTheForegroundAndReportsIt() {
        assertRunsInForeground()
        val manager = create().getSystemService(NotificationManager::class.java)
        assertNotNull(manager.getNotificationChannel("deck_downloads"))
    }

    @Test
    @Config(sdk = [28])
    fun runsWithoutAServiceTypeBeforeAndroid10() = assertRunsInForeground()

    @Test
    @Config(sdk = [25])
    fun runsWithoutAChannelBeforeAndroid8() = assertRunsInForeground()

    @Test
    fun stopsWithoutReportingWhenAndroidRefuses() {
        val service = spy(create())
        doThrow(IllegalStateException("not allowed"))
            .`when`(service).startForeground(anyInt(), any(), anyInt())

        assertEquals(Service.START_NOT_STICKY, service.onStartCommand(null, 0, 1))

        verify(service).stopSelf()
        assertTrue(reported.isEmpty())
    }

    @Test
    fun stopsAtTheDailyTimeLimit() {
        val service = create()

        service.onTimeout(1, 0)

        assertTrue(shadowOf(service).isStoppedBySelf)
    }

    @Test
    fun stopsWhenTheTaskIsRemoved() {
        val service = create()

        service.onTaskRemoved(null)

        assertTrue(shadowOf(service).isStoppedBySelf)
    }

    @Test
    fun runsAndEndsWithNobodyListening() {
        DownloadService.onRunning = null
        val service = create()

        assertEquals(Service.START_NOT_STICKY, service.onStartCommand(null, 0, 1))
        assertNotNull(shadowOf(service).lastForegroundNotification)
        service.onDestroy()

        assertTrue(reported.isEmpty())
    }

    @Test
    fun reportsItsEnd() {
        create().onDestroy()

        assertEquals(listOf(false), reported)
    }
}
