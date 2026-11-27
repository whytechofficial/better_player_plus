package uz.shs.better_player_plus

import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

// Beta116 (Kaveri): the ClearKey branch of setDataSource used to build a
// DefaultDrmSessionManager and discard it without assigning it, so
// ExoPlayer ran with no DRM session manager at all and every CENC track
// read FORMAT_UNSUPPORTED_DRM (support=2) — nothing was ever selected and
// no decoder was ever created, while the unencrypted WWE HLS channel
// played fine. buildDrmSessionManager is the extracted construction, so
// these tests assert the property that was broken: a ClearKey config
// produces a non-null manager.
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28], manifest = Config.NONE)
class ClearKeyDrmSessionManagerTest {
    // A realistic ClearKey JSON body, as the Dart side builds it from a
    // kid:key pair. Only its presence matters here — the bytes are never
    // a real key.
    private val clearKeyJson =
        "{\"type\":\"temporary\",\"keys\":[{\"kty\":\"oct\",\"kid\":\"AAAAAAAAAAAAAAAAAAAAAA\",\"k\":\"AAAAAAAAAAAAAAAAAAAAAA\"}]}"

    @Test fun clearKeyConfigProducesAManager() {
        val manager = buildDrmSessionManager(
            licenseUrl = null,
            drmHeaders = null,
            clearKey = clearKeyJson,
        )
        assertNotNull(
            "A ClearKey config must produce a DRM session manager — " +
                "without one, ExoPlayer marks every CENC track " +
                "FORMAT_UNSUPPORTED_DRM and nothing plays",
            manager,
        )
    }

    @Test fun noDrmConfigProducesNoManager() {
        assertNull(
            buildDrmSessionManager(
                licenseUrl = null,
                drmHeaders = null,
                clearKey = null,
            ),
        )
    }

    @Test fun emptyClearKeyProducesNoManager() {
        assertNull(
            buildDrmSessionManager(
                licenseUrl = null,
                drmHeaders = null,
                clearKey = "",
            ),
        )
    }

    @Test fun widevineLicenseProducesAManager() {
        // Unchanged branch, moved verbatim into buildDrmSessionManager:
        // a Widevine license URL must still produce a manager.
        val manager = buildDrmSessionManager(
            licenseUrl = "https://license.example.test/widevine",
            drmHeaders = mapOf("X-Custom" to "value"),
            clearKey = null,
        )
        assertNotNull(manager)
    }
}
