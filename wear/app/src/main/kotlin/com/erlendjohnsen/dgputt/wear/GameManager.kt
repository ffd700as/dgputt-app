package com.erlendjohnsen.dgputt.wear

import android.app.Application
import android.util.Log
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import com.erlendjohnsen.dgputt.wear.data.Haptics
import com.erlendjohnsen.dgputt.wear.data.RoundPersistence
import com.erlendjohnsen.dgputt.wear.data.RoundStats
import com.erlendjohnsen.dgputt.wear.data.ResultQueue
import com.erlendjohnsen.dgputt.wear.data.UserStateStore
import com.erlendjohnsen.dgputt.wear.data.WearSession
import com.erlendjohnsen.dgputt.wear.data.WearUserState
import com.erlendjohnsen.dgputt.wear.data.bool
import com.erlendjohnsen.dgputt.wear.data.int
import com.erlendjohnsen.dgputt.wear.data.map
import com.erlendjohnsen.dgputt.wear.data.string
import com.erlendjohnsen.dgputt.wear.data.stringList
import com.erlendjohnsen.dgputt.wear.games.DST_SLOTS
import com.erlendjohnsen.dgputt.wear.games.FixedDistanceGame
import com.erlendjohnsen.dgputt.wear.games.FroysaGame
import com.erlendjohnsen.dgputt.wear.games.Game
import com.erlendjohnsen.dgputt.wear.games.GameResult
import com.erlendjohnsen.dgputt.wear.games.GameState
import com.erlendjohnsen.dgputt.wear.games.HundredGame
import com.erlendjohnsen.dgputt.wear.games.JylyGame
import com.erlendjohnsen.dgputt.wear.games.StormPuttGame

enum class Screen { WAITING, PLAYING, COMPLETE }

/**
 * Holds the active game instance, navigation state and phone-synced state.
 * Mirrors the watchOS `GameManager`, driving Compose state instead of Combine.
 */
class GameManager(app: Application) : AndroidViewModel(app), WearSession.Listener {

    private val session = WearSession(app).also { it.listener = this }
    private val haptics = Haptics(app)

    var screen by mutableStateOf(Screen.WAITING)
        private set
    var uiState by mutableStateOf<GameState?>(null)
        private set
    var lastResult by mutableStateOf<GameResult?>(null)
        private set
    var chosenTags by mutableStateOf<List<String>>(emptyList())
        private set

    /** Config pushed by the phone, offered as a ready-to-start game. */
    var pendingConfig by mutableStateOf<Map<String, Any?>?>(null)
        private set

    var userState by mutableStateOf<WearUserState?>(null)
        private set
    var roundStats by mutableStateOf<RoundStats?>(null)
        private set
    var reachable by mutableStateOf(false)
        private set

    /** Catalog id of the running game (for color/title); null when idle. */
    var activeGameId by mutableStateOf<String?>(null)
        private set

    private var currentGame: Game? = null
    private var activeConfig: Map<String, Any?>? = null

    init {
        userState = UserStateStore.load(app)
        session.start()
        restoreActiveRound()
        refreshReachability()
    }

    fun refreshReachability() {
        session.refreshReachability { reachable = it }
    }

    // --- Phone context -------------------------------------------------------

    override fun onPhoneContext(context: Map<String, Any?>) {
        context.map("userState")?.let { stateMap ->
            WearUserState.fromMap(stateMap)?.let {
                userState = it
                UserStateStore.save(getApplication(), stateMap)
            }
        }
        context.map("roundStats")?.let { roundStats = RoundStats.fromMap(it) }
        context.stringList("ackedRounds").let { acked ->
            if (acked.isNotEmpty()) ResultQueue.prune(getApplication(), acked)
        }

        when (context.string("type")) {
            "config" -> {
                val hadConfig = pendingConfig != null
                pendingConfig = context
                if (!hadConfig && screen == Screen.WAITING) haptics.start()
            }
            "clear" -> pendingConfig = null
        }
    }

    // --- Starting games ------------------------------------------------------

    /**
     * dstIndex arrives straight off the wire and is used to index the fixed-size
     * per-distance arrays, so an out-of-range value from a different phone build
     * would throw mid-round - and then on every launch after, since the active
     * round is persisted and replayed. Clamp it instead.
     */
    private fun Map<String, Any?>.dstIndex(max: Int): Int =
        (int("dstIndex") ?: 0).coerceIn(0, max)

    private fun makeGame(config: Map<String, Any?>): Game? {
        val distances = config.stringList("distances")
        return when (config.string("game")) {
            "stormputt" -> StormPuttGame(distances)
            "fifty" -> FixedDistanceGame(
                gameName = "Fifty", statsPrefix = "fifty", rounds = 10,
                dstIndex = config.dstIndex(DST_SLOTS - 1),
                dstLabel = config.string("dstLabel") ?: "", distances = distances,
            )
            "twenty" -> FixedDistanceGame(
                gameName = "twenty", statsPrefix = "twenty", rounds = 4,
                dstIndex = config.dstIndex(DST_SLOTS - 1),
                dstLabel = config.string("dstLabel") ?: "", distances = distances,
            )
            "jyly" -> JylyGame(
                // Only 0 (normal) and 1 (long) exist; the distance ladder walks
                // off the end of the per-distance arrays beyond that.
                dstIndex = config.dstIndex(1),
                distances = distances,
                rated = config.bool("rated") ?: true,
            )
            "froysa" -> FroysaGame(distances)
            "hundred" -> HundredGame(
                dstIndex = config.dstIndex(DST_SLOTS - 1),
                dstLabel = config.string("dstLabel") ?: "", distances = distances,
            )
            else -> null
        }
    }

    /** Start a game from a config (phone-pushed or built locally on the watch). */
    fun startGame(config: Map<String, Any?>) {
        val gameId = config.string("game") ?: return
        val game = makeGame(config) ?: return

        currentGame = game
        activeConfig = config
        activeGameId = catalogId(game)
        chosenTags = emptyList()
        pendingConfig = null
        uiState = game.state
        screen = Screen.PLAYING

        RoundPersistence.save(getApplication(), config, emptyList(), emptyList())
        session.sendRoundStarted(gameId, game.statsKey)
    }

    private fun restoreActiveRound() {
        val saved = RoundPersistence.load(getApplication()) ?: return
        val game = makeGame(saved.config) ?: return

        // Replaying a persisted round runs game logic over stored input. If that
        // ever throws, dropping the round costs one session - keeping it would
        // crash the app on every launch until the user clears app data.
        val replayed = runCatching { saved.hits.forEach { game.setScore(it) } }.isSuccess
        if (!replayed) {
            Log.w(TAG, "Discarding an active round that could not be restored")
            RoundPersistence.clear(getApplication())
            return
        }

        currentGame = game
        activeConfig = saved.config
        activeGameId = catalogId(game)
        chosenTags = saved.tags
        uiState = game.state
        screen = Screen.PLAYING
    }

    // --- In-round actions ----------------------------------------------------

    fun scoreHits(hits: Int) {
        val game = currentGame ?: return
        game.setScore(hits)
        val state = game.state
        uiState = state
        if (state.isFinished) haptics.success() else haptics.start()
        persistProgress(state)
        sendLiveUpdate(state)
    }

    fun undoLast() {
        val game = currentGame ?: return
        game.goBack()
        val state = game.state
        uiState = state
        haptics.click()
        persistProgress(state)
        sendLiveUpdate(state)
    }

    fun finishEarly() {
        val game = currentGame as? HundredGame ?: return
        game.finishEarly()
        uiState = game.state
        haptics.stop()
        sendLiveUpdate(game.state)
    }

    fun cancelRound() {
        session.sendRoundCancelled()
        endActiveRound()
        screen = Screen.WAITING
    }

    fun toggleTag(title: String) {
        chosenTags = if (chosenTags.contains(title)) {
            chosenTags - title
        } else {
            chosenTags + title
        }
        currentGame?.let { persistProgress(it.state) }
    }

    fun finishRound() {
        val game = currentGame ?: return
        var result = game.buildResult()
        if (chosenTags.isNotEmpty()) {
            result = result.copy(chosenTags = (result.chosenTags ?: emptyList()) + chosenTags)
        }
        lastResult = result
        session.sendResult(result.toMap())
        haptics.success()
        RoundPersistence.clear(getApplication())
        screen = Screen.COMPLETE
    }

    fun reset() {
        endActiveRound()
        lastResult = null
        screen = Screen.WAITING
    }

    fun dismissPendingConfig() {
        pendingConfig = null
    }

    // --- Helpers -------------------------------------------------------------

    private fun catalogId(game: Game): String = when (game) {
        is StormPuttGame -> "stormputt"
        is FroysaGame -> "froysa"
        is HundredGame -> "hundred"
        is FixedDistanceGame -> if (game.statsKey.startsWith("twenty")) "twenty" else "fifty"
        else -> "jyly"
    }

    private fun persistProgress(state: GameState) {
        val config = activeConfig ?: return
        val hits = state.hitsPerSequence.take(state.gameInit)
        RoundPersistence.save(getApplication(), config, hits, chosenTags)
    }

    private fun endActiveRound() {
        currentGame = null
        activeConfig = null
        activeGameId = null
        chosenTags = emptyList()
        uiState = null
        RoundPersistence.clear(getApplication())
    }

    private fun sendLiveUpdate(state: GameState) {
        val payload = hashMapOf<String, Any>(
            "gameInit" to state.gameInit,
            "score" to state.score,
            "hits" to state.hits,
            "putts" to state.putts,
            "percent" to state.percent,
            "hitsPerSequence" to ArrayList(state.hitsPerSequence),
            "puttsPerSequence" to ArrayList(state.puttsPerSequence),
            "hitsPerDst" to ArrayList(state.hitsPerDst),
            "puttsPerDst" to ArrayList(state.puttsPerDst),
        )
        (currentGame as? JylyGame)?.let {
            payload["roundDst"] = it.roundDst
            payload["totalHits"] = it.totalHits
        }
        session.sendScoreUpdate(payload)
    }

    override fun onCleared() {
        session.stop()
        super.onCleared()
    }

    private companion object {
        const val TAG = "GameManager"
    }
}
