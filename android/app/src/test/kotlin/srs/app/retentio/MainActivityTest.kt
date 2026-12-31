package srs.app.retentio

import android.content.ComponentName
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.StandardMethodCodec
import java.nio.ByteBuffer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.ArgumentMatchers.any
import org.mockito.Mockito.doThrow
import org.mockito.Mockito.mock
import org.mockito.Mockito.spy
import org.mockito.Mockito.`when`
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

private const val CHANNEL = "srs.app.retentio/download_service"

/** Keeps the handler of the channel and what is sent to Dart. */
private class FakeMessenger : BinaryMessenger {
    var handler: BinaryMessenger.BinaryMessageHandler? = null
    val sent = mutableListOf<MethodCall>()

    override fun send(channel: String, message: ByteBuffer?) = send(channel, message, null)

    override fun send(channel: String, message: ByteBuffer?, callback: BinaryMessenger.BinaryReply?) {
        message!!.rewind()
        sent.add(StandardMethodCodec.INSTANCE.decodeMethodCall(message))
    }

    override fun setMessageHandler(channel: String, handler: BinaryMessenger.BinaryMessageHandler?) {
        assertEquals(CHANNEL, channel)
        this.handler = handler
    }
}

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class MainActivityTest {
    private val messenger = FakeMessenger()
    private val engine = mock(FlutterEngine::class.java)
    private val activity = spy(Robolectric.buildActivity(MainActivity::class.java).get())
    private val service get() = ComponentName(activity, DownloadService::class.java)

    @Before
    fun configure() {
        val executor = mock(DartExecutor::class.java)
        `when`(executor.binaryMessenger).thenReturn(messenger)
        `when`(engine.dartExecutor).thenReturn(executor)
        // The plugins come from the host, so none are registered on the mock engine.
        val delegate = FlutterActivity::class.java.getDeclaredField("delegate")
        delegate.isAccessible = true
        val host = mock(delegate.type) { call ->
            if (call.method.name == "isFlutterEngineFromHost") true else null
        }
        delegate.set(activity, host)
        activity.configureFlutterEngine(engine)
    }

    /** The reply of [method], or null when it is not implemented. */
    private fun call(method: String): ByteBuffer? {
        var reply: ByteBuffer? = null
        var replied = false
        val message = StandardMethodCodec.INSTANCE.encodeMethodCall(MethodCall(method, null))
        message.rewind()
        messenger.handler!!.onMessage(message) {
            reply = it
            replied = true
        }
        // A handler that never answers would leave the Dart call pending.
        assertTrue(replied)
        reply?.rewind()
        return reply
    }

    @Test
    fun startStartsTheService() {
        assertNull(StandardMethodCodec.INSTANCE.decodeEnvelope(call("start")!!))

        assertEquals(service, shadowOf(activity.application).nextStartedService.component)
    }

    @Test
    fun aRefusedStartIsAnError() {
        doThrow(IllegalStateException("in the background")).`when`(activity).startService(any(Intent::class.java))

        val error = runCatching { StandardMethodCodec.INSTANCE.decodeEnvelope(call("start")!!) }

        assertEquals("in the background", error.exceptionOrNull()!!.message)
    }

    @Test
    fun stopStopsTheService() {
        assertNull(StandardMethodCodec.INSTANCE.decodeEnvelope(call("stop")!!))

        assertEquals(service, shadowOf(activity.application).nextStoppedService.component)
    }

    @Test
    fun otherMethodsAreNotImplemented() = assertNull(call("other"))

    @Test
    fun tellsDartWhetherTheServiceRuns() {
        DownloadService.onRunning!!.invoke(true)

        assertEquals("running", messenger.sent.single().method)
        assertEquals(true, messenger.sent.single().arguments)
    }

    @Test
    fun theEngineGoingAwayStopsTheService() {
        activity.cleanUpFlutterEngine(engine)

        assertNull(DownloadService.onRunning)
        assertEquals(service, shadowOf(activity.application).nextStoppedService.component)
    }
}
