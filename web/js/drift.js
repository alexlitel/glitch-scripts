'use strict';

// ============================================================================
// CHANNEL SHIFTER — Auto Drift Dual-Buffer Crossfade & Fullscreen Controller
// ============================================================================

window.createDriftController = function createDriftController(deps) {
  const { $, getState, getPreview, getOutputCanvas, getOutputCtx, getZoomMode, hasFullSource, applyZoom, syncUiFromState, scheduleRender, showToast } = deps;
  const { renderChannelShifter } = window.ChannelShifterCore;
  const { randomSeed, randomParams, describePipeline } = window.ChannelShifterState;

  const drift = {
    active: false,
    isFullscreen: false,
    fitMode: 'fit',
    controlsHidden: false,
    isPaused: false,
    shiftSeed: true,
    shiftParams: true,
    holdDuration: 1.0,
    fadeDuration: 1.0,
    maxHistory: 15,
    history: [],
    historyIndex: -1,
    currentCard: null,
    nextCard: null,
    isTransitioning: false,
    transitionElapsed: 0,
    _activeDur: 0,
    _lastTs: 0,
    _rafId: null,
    _holdTimer: null,
    _uid: 1,
    _bufA: null,
    _ctxA: null,
    _bufB: null,
    _ctxB: null,
    _bakedAId: null,
    _bakedBId: null,

    _ensureBuffers() {
      const { imageData } = getPreview();
      if (!imageData) return false;
      const w = imageData.width;
      const h = imageData.height;
      if (!this._bufA) {
        this._bufA = document.createElement('canvas');
        this._ctxA = this._bufA.getContext('2d', { alpha: false });
        this._bufB = document.createElement('canvas');
        this._ctxB = this._bufB.getContext('2d', { alpha: false });
      }
      if (this._bufA.width !== w || this._bufA.height !== h) {
        this._bufA.width = w;
        this._bufA.height = h;
        this._bufB.width = w;
        this._bufB.height = h;
        this._bakedAId = null;
        this._bakedBId = null;
      }
      return true;
    },

    _makeCardFromState() {
      const st = getState();
      return {
        id: this._uid++,
        seed: st.seed,
        params: { ...st, manualChannels: false }
      };
    },

    _buildNextCard() {
      const base = this.currentCard || this._makeCardFromState();
      const seed = this.shiftSeed ? randomSeed() : base.seed;
      const params = this.shiftParams ? randomParams(base.params) : { ...base.params };
      return { id: this._uid++, seed, params };
    },

    _bake(card, ctx, which) {
      const { imageData, scale, outBuffer } = getPreview();
      if (!card || !imageData) return;
      if (which === 'A' && this._bakedAId === card.id) return;
      if (which === 'B' && this._bakedBId === card.id) return;
      renderChannelShifter(imageData, { ...card.params, seed: card.seed }, scale, outBuffer);
      ctx.putImageData(outBuffer, 0, 0);
      if (which === 'A') this._bakedAId = card.id;
      else this._bakedBId = card.id;
    },

    _drawFrame() {
      if (!this.currentCard || !this._ensureBuffers()) return;
      const outCanvas = getOutputCanvas();
      const outCtx = getOutputCtx();

      this._bake(this.currentCard, this._ctxA, 'A');
      outCtx.globalAlpha = 1;
      outCtx.drawImage(this._bufA, 0, 0, outCanvas.width, outCanvas.height);

      if (this.isTransitioning && this.nextCard) {
        const dur = this._activeDur || Math.max(0.1, this.fadeDuration);
        const t = Math.min(1, Math.max(0, this.transitionElapsed / dur));
        const eased = t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;
        this._bake(this.nextCard, this._ctxB, 'B');
        outCtx.globalAlpha = eased;
        outCtx.drawImage(this._bufB, 0, 0, outCanvas.width, outCanvas.height);
        outCtx.globalAlpha = 1;
      }

      $('hudPipeline').textContent = describePipeline(this.currentCard.params);
      $('hudTime').textContent = `DRIFT #${this.currentCard.seed}`;
    },

    _syncUi() {
      $('btnAutoMode').setAttribute('aria-pressed', String(this.active));
      $('appShell').classList.toggle('is-auto-mode', this.active);
      $('appShell').classList.toggle('is-drift-fullscreen', this.active && this.isFullscreen);
      $('appShell').classList.toggle('is-drift-fill', this.active && this.isFullscreen && this.fitMode === 'fill');
      $('appShell').classList.toggle('is-controls-hidden', this.active && this.isFullscreen && this.controlsHidden);
      $('driftBar').hidden = !this.active;
      $('driftFsCorner').hidden = !(this.active && this.isFullscreen);
      $('driftFitFill').textContent = this.fitMode === 'fill' ? 'FILL' : 'FIT';
      $('driftFitFill').setAttribute('aria-pressed', String(this.fitMode === 'fill'));
      $('driftToggleControls').textContent = this.controlsHidden ? 'CTRL' : 'HIDE';
      $('driftFullscreen').setAttribute('aria-pressed', String(this.isFullscreen));
      $('driftPlayPause').textContent = this.isPaused ? 'PLAY' : 'PAUSE';
      $('driftPlayPause').setAttribute('aria-label', this.isPaused ? 'Play drift' : 'Pause drift');
      $('driftPrev').disabled = this.historyIndex <= 0;
      $('driftLockSeed').setAttribute('aria-pressed', String(this.shiftSeed));
      $('driftLockParams').setAttribute('aria-pressed', String(this.shiftParams));
      $('driftCounter').textContent = this.history.length ? `${this.historyIndex + 1}/${this.history.length}` : '0/0';
    },

    _clearTimers() {
      if (this._rafId !== null) {
        cancelAnimationFrame(this._rafId);
        this._rafId = null;
      }
      if (this._holdTimer !== null) {
        clearTimeout(this._holdTimer);
        this._holdTimer = null;
      }
    },

    _scheduleNext() {
      if (!this.active || !getPreview().imageData || document.hidden) {
        this._clearTimers();
        return;
      }
      if (this.isTransitioning) {
        if (this._holdTimer !== null) { clearTimeout(this._holdTimer); this._holdTimer = null; }
        if (this._rafId === null) this._rafId = requestAnimationFrame((ts) => this._tick(ts));
        return;
      }
      if (this._rafId !== null) { cancelAnimationFrame(this._rafId); this._rafId = null; }
      if (!this.isPaused && (this.shiftSeed || this.shiftParams) && this._holdTimer === null) {
        const ms = Math.max(50, this.holdDuration * 1000);
        this._holdTimer = setTimeout(() => {
          this._holdTimer = null;
          if (this.active && !this.isPaused && !document.hidden && !this.isTransitioning && (this.shiftSeed || this.shiftParams)) {
            this.next(true);
          }
        }, ms);
      }
    },

    _commit() {
      if (!this.nextCard) return;
      const tb = this._bufA; const tc = this._ctxA;
      this._bufA = this._bufB; this._ctxA = this._ctxB;
      this._bufB = tb; this._ctxB = tc;
      this._bakedAId = this._bakedBId;
      this._bakedBId = null;
      this.currentCard = this.nextCard;
      this.nextCard = null;
      this.isTransitioning = false;
      this.transitionElapsed = 0;
      const st = getState();
      st.seed = this.currentCard.seed;
      Object.assign(st, this.currentCard.params);
      this._syncUi();
    },

    _startTransition(card, overrideDur = null) {
      this._clearTimers();
      const dur = overrideDur !== null ? overrideDur : this.fadeDuration;
      this.nextCard = card;
      this._bakedBId = null;
      if (dur <= 0.05) {
        this._ensureBuffers();
        this._bake(card, this._ctxB, 'B');
        this._commit();
        this._drawFrame();
        this._scheduleNext();
        return;
      }
      this.isTransitioning = true;
      this.transitionElapsed = 0;
      this._activeDur = dur;
      this._lastTs = 0;
      this._ensureBuffers();
      this._bake(this.currentCard, this._ctxA, 'A');
      this._bake(this.nextCard, this._ctxB, 'B');
      this._rafId = requestAnimationFrame((ts) => this._tick(ts));
    },

    _tick(ts) {
      this._rafId = null;
      if (!this.active || document.hidden || !this.isTransitioning) return;
      if (!this._lastTs) this._lastTs = ts;
      const dt = Math.min(0.1, Math.max(0, (ts - this._lastTs) / 1000));
      this._lastTs = ts;
      this.transitionElapsed += dt;
      const dur = this._activeDur || Math.max(0.1, this.fadeDuration);
      if (this.transitionElapsed >= dur) {
        this._commit();
        this._drawFrame();
        if (!this.isPaused && (this.shiftSeed || this.shiftParams) && this.holdDuration <= 0) {
          this.next(true);
          return;
        }
        this._scheduleNext();
        return;
      }
      this._drawFrame();
      this._rafId = requestAnimationFrame((t) => this._tick(t));
    },

    start() {
      this.active = true;
      this.isPaused = false;
      this._clearTimers();
      if (getPreview().imageData) {
        this._ensureBuffers();
        const first = this._makeCardFromState();
        this.history = [first];
        this.historyIndex = 0;
        this.currentCard = first;
        this.nextCard = null;
        this.isTransitioning = false;
        this._bakedAId = null;
        this._bakedBId = null;
        this._drawFrame();
        this._scheduleNext();
      }
      this._syncUi();
      if (getZoomMode() === 'fit' && hasFullSource()) applyZoom();
    },

    stop() {
      this.active = false;
      if (this.isFullscreen) this.setFullscreen(false);
      this._clearTimers();
      if (this.currentCard) {
        const st = getState();
        st.seed = this.currentCard.seed;
        Object.assign(st, this.currentCard.params);
        syncUiFromState();
      }
      this._syncUi();
      scheduleRender(true, false);
      if (getZoomMode() === 'fit' && hasFullSource()) applyZoom();
    },

    toggle() {
      if (this.active) {
        this.stop();
        showToast('AUTO DRIFT OFF');
      } else {
        this.start();
        showToast('AUTO DRIFT ON');
      }
    },

    setFullscreen(enabled) {
      const next = Boolean(enabled);
      this.isFullscreen = next;
      if (!next) this.controlsHidden = false;
      if (next) {
        const el = $('appShell');
        if (el && el.requestFullscreen && !document.fullscreenElement) {
          el.requestFullscreen().catch(() => {});
        }
      } else if (document.fullscreenElement && document.exitFullscreen) {
        document.exitFullscreen().catch(() => {});
      }
      this._syncUi();
      if (getZoomMode() === 'fit' && hasFullSource()) {
        requestAnimationFrame(() => applyZoom());
      }
    },

    toggleFullscreen() {
      this.setFullscreen(!this.isFullscreen);
    },

    toggleFitMode() {
      this.fitMode = this.fitMode === 'fill' ? 'fit' : 'fill';
      this._syncUi();
      if (getZoomMode() === 'fit' && hasFullSource()) {
        requestAnimationFrame(() => applyZoom());
      }
    },

    toggleControls() {
      this.controlsHidden = !this.controlsHidden;
      this._syncUi();
    },

    togglePause() {
      this.isPaused = !this.isPaused;
      if (this.isPaused) this._clearTimers();
      else this._scheduleNext();
      this._syncUi();
      showToast(this.isPaused ? 'DRIFT PAUSED' : 'DRIFT PLAYING');
    },

    next(force = false) {
      if (!getPreview().imageData) return;
      if (this.isTransitioning && this.nextCard) this._commit();
      if (!force && this.historyIndex < this.history.length - 1) {
        this.historyIndex += 1;
        this._startTransition(this.history[this.historyIndex], this.isPaused ? Math.min(0.6, this.fadeDuration) : null);
        this._syncUi();
        return;
      }
      if (!this.shiftSeed && !this.shiftParams) {
        showToast('SEED & PARAMS LOCKED');
        return;
      }
      const card = this._buildNextCard();
      this.history.push(card);
      if (this.history.length > this.maxHistory) this.history.shift();
      this.historyIndex = this.history.length - 1;
      this._startTransition(card, this.isPaused ? Math.min(0.6, this.fadeDuration) : null);
      this._syncUi();
    },

    prev() {
      if (!getPreview().imageData || this.historyIndex <= 0) return;
      if (this.isTransitioning && this.nextCard) this._commit();
      this.historyIndex -= 1;
      this._startTransition(this.history[this.historyIndex], Math.min(0.55, this.fadeDuration));
      this._syncUi();
    }
  };

  document.addEventListener('visibilitychange', () => {
    if (!drift.active) return;
    if (document.hidden) drift._clearTimers();
    else drift._scheduleNext();
  });

  return drift;
};
