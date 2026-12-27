(() => {
  const RELEASE_BASE = "https://github.com/pauliedunne/openwasd/releases/latest/download";

  // 1. Auto-detect visitor OS and highlight matching download button + setup tab
  const ua = (navigator.userAgent || "").toLowerCase();
  let detectedOs = "windows";
  if (ua.includes("mac os") || ua.includes("macintosh")) {
    detectedOs = "macos";
  } else if (ua.includes("linux") && !ua.includes("android")) {
    detectedOs = "linux";
  }

  const downloadConfig = {
    windows: {
      label: "Download for Windows (x64)",
      meta: "Setup .exe",
      url: `${RELEASE_BASE}/OpenWASD-Setup-x64.exe`,
      linkId: "dl-windows",
    },
    macos: {
      label: "Download for macOS",
      meta: "App ZIP",
      url: `${RELEASE_BASE}/OpenWASD-macOS.zip`,
      linkId: "dl-macos",
    },
    linux: {
      label: "Download for Linux (x64)",
      meta: "tar.gz Bundle",
      url: `${RELEASE_BASE}/OpenWASD-Linux-x64.tar.gz`,
      linkId: "dl-linux",
    },
  };

  const primaryBtn = document.getElementById("primary-download-btn");
  const primaryLabel = document.getElementById("primary-download-label");
  const cfg = downloadConfig[detectedOs];
  if (primaryBtn && primaryLabel && cfg) {
    primaryBtn.href = cfg.url;
    primaryLabel.textContent = cfg.label;
    const metaEl = primaryBtn.querySelector(".btn-meta");
    if (metaEl) metaEl.textContent = cfg.meta;
    const linkEl = document.getElementById(cfg.linkId);
    if (linkEl) linkEl.classList.add("detected");
  }

  // 2. Setup OS tabs
  const osTabs = document.querySelectorAll(".os-tab");
  const osPanes = document.querySelectorAll(".setup-pane");

  function selectSetupTab(osName) {
    osTabs.forEach((tab) => {
      const active = tab.dataset.os === osName;
      tab.classList.toggle("active", active);
      tab.setAttribute("aria-selected", String(active));
    });
    osPanes.forEach((pane) => {
      pane.classList.toggle("active", pane.id === `pane-${osName}`);
    });
  }

  osTabs.forEach((tab) => {
    tab.addEventListener("click", () => selectSetupTab(tab.dataset.os));
  });
  selectSetupTab(detectedOs);

  // 3. Analog Stick Curve & Hair-Trigger Math (mirrors engine/src/curves.rs)
  const curveState = {
    preset: "linear",
    deadzone: 0.08,
    testDeflection: 0.0,
    testTrigger: 0.0,
    hairTrigger: false,
  };

  function evalCurve(t, preset) {
    const c = Math.max(0, Math.min(1, t));
    switch (preset) {
      case "smooth":
        return c * c * (3 - 2 * c);
      case "aggressive":
        return Math.pow(c, 0.65);
      case "delayed":
        return Math.pow(c, 1.85);
      case "precision":
        return 0.35 * c + 0.65 * Math.pow(c, 2.6);
      default:
        return c;
    }
  }

  function evalStickMag(rawMag) {
    const inner = curveState.deadzone;
    const outer = 0.98;
    if (rawMag <= inner) return 0;
    const norm = Math.max(0, Math.min(1, (rawMag - inner) / (outer - inner)));
    return evalCurve(norm, curveState.preset);
  }

  function evalTrigger(raw) {
    if (raw <= 0.04) return 0;
    if (curveState.hairTrigger) return 1.0;
    return Math.max(0, Math.min(1, (raw - 0.04) / 0.91));
  }

  const curveCanvas = document.getElementById("curve-canvas");
  const curveCtx = curveCanvas ? curveCanvas.getContext("2d") : null;

  function drawCurveChart(liveMag) {
    if (!curveCtx || !curveCanvas) return;
    const w = curveCanvas.width;
    const h = curveCanvas.height;
    curveCtx.clearRect(0, 0, w, h);

    // Subtle 4x4 measurement lines inside chart
    curveCtx.strokeStyle = "#222831";
    curveCtx.lineWidth = 1;
    for (let i = 1; i < 4; i++) {
      const x = (w * i) / 4;
      const y = (h * i) / 4;
      curveCtx.beginPath();
      curveCtx.moveTo(x, 0);
      curveCtx.lineTo(x, h);
      curveCtx.stroke();
      curveCtx.beginPath();
      curveCtx.moveTo(0, y);
      curveCtx.lineTo(w, y);
      curveCtx.stroke();
    }

    // Deadzone band
    const dzWidth = w * curveState.deadzone;
    curveCtx.fillStyle = "rgba(255, 90, 44, 0.14)";
    curveCtx.fillRect(0, 0, dzWidth, h);

    // Linear reference
    curveCtx.strokeStyle = "rgba(154, 163, 174, 0.25)";
    curveCtx.beginPath();
    curveCtx.moveTo(0, h);
    curveCtx.lineTo(w, 0);
    curveCtx.stroke();

    // Curve path
    curveCtx.strokeStyle = "#ff5a2c";
    curveCtx.lineWidth = 2.5;
    curveCtx.beginPath();
    const steps = 64;
    for (let i = 0; i <= steps; i++) {
      const xNorm = i / steps;
      const yNorm = evalStickMag(xNorm);
      const px = xNorm * w;
      const py = h - yNorm * h;
      if (i === 0) curveCtx.moveTo(px, py);
      else curveCtx.lineTo(px, py);
    }
    curveCtx.stroke();

    // Live indicator dot
    const clamped = Math.max(0, Math.min(1, liveMag));
    const outY = evalStickMag(clamped);
    const dotX = clamped * w;
    const dotY = h - outY * h;
    curveCtx.fillStyle = "#f2f4f7";
    curveCtx.beginPath();
    curveCtx.arc(dotX, dotY, 5.5, 0, Math.PI * 2);
    curveCtx.fill();
    curveCtx.fillStyle = "#22c58b";
    curveCtx.beginPath();
    curveCtx.arc(dotX, dotY, 3.2, 0, Math.PI * 2);
    curveCtx.fill();
  }

  // Curve UI controls
  document.querySelectorAll(".chip[data-curve]").forEach((btn) => {
    btn.addEventListener("click", () => {
      curveState.preset = btn.dataset.curve;
      document.querySelectorAll(".chip[data-curve]").forEach((b) => {
        b.classList.toggle("active", b === btn);
      });
      renderWorkbench();
    });
  });

  const dzSlider = document.getElementById("slider-deadzone");
  const dzVal = document.getElementById("val-deadzone");
  if (dzSlider) {
    dzSlider.addEventListener("input", () => {
      curveState.deadzone = Number(dzSlider.value) / 100;
      if (dzVal) dzVal.textContent = `${dzSlider.value}%`;
      renderWorkbench();
    });
  }

  const defSlider = document.getElementById("slider-deflection");
  const defVal = document.getElementById("val-deflection");
  if (defSlider) {
    defSlider.addEventListener("input", () => {
      curveState.testDeflection = Number(defSlider.value) / 100;
      if (defVal) defVal.textContent = curveState.testDeflection.toFixed(2);
      renderWorkbench();
    });
  }

  const trigSlider = document.getElementById("slider-trigger");
  const trigVal = document.getElementById("val-trigger");
  if (trigSlider) {
    trigSlider.addEventListener("input", () => {
      curveState.testTrigger = Number(trigSlider.value) / 100;
      if (trigVal) trigVal.textContent = `${trigSlider.value}%`;
      renderWorkbench();
    });
  }

  const hairChk = document.getElementById("chk-hair-trigger");
  if (hairChk) {
    hairChk.addEventListener("change", () => {
      curveState.hairTrigger = hairChk.checked;
      renderWorkbench();
    });
  }

  // 4. Interactive Demo Buttons + Live HTML5 Gamepad API polling
  const demoPressed = new Set();
  const padButtons = document.querySelectorAll(".pad-btn[data-btn]");

  padButtons.forEach((el) => {
    el.addEventListener("click", () => {
      const id = el.dataset.btn;
      if (demoPressed.has(id)) demoPressed.delete(id);
      else demoPressed.add(id);
      renderWorkbench();
    });
  });

  const resetBtn = document.getElementById("reset-demo-btn");
  if (resetBtn) {
    resetBtn.addEventListener("click", () => {
      demoPressed.clear();
      curveState.testDeflection = 0;
      curveState.testTrigger = 0;
      if (defSlider) defSlider.value = "0";
      if (defVal) defVal.textContent = "0.00";
      if (trigSlider) trigSlider.value = "0";
      if (trigVal) trigVal.textContent = "0%";
      renderWorkbench();
    });
  }

  // Standard W3C Gamepad mapping -> OpenWASD LogicalButton IDs
  const STANDARD_MAP = [
    "south",
    "east",
    "west",
    "north",
    "left_bumper",
    "right_bumper",
    "left_trigger_btn",
    "right_trigger_btn",
    "back",
    "start",
    "left_stick",
    "right_stick",
    "dpad_up",
    "dpad_down",
    "dpad_left",
    "dpad_right",
    "guide",
    "assistant",
    "capture",
  ];

  const XBOX_NAMES = {
    south: "Xbox A",
    east: "Xbox B",
    west: "Xbox X",
    north: "Xbox Y",
    left_bumper: "Xbox LB",
    right_bumper: "Xbox RB",
    left_trigger_btn: "Xbox LT",
    right_trigger_btn: "Xbox RT",
    back: "Xbox View",
    start: "Xbox Menu",
    guide: "Xbox Guide",
    dpad_up: "D-Up",
    dpad_down: "D-Down",
    dpad_left: "D-Left",
    dpad_right: "D-Right",
  };

  const SHIFT1_NAMES = {
    south: "Mouse Left Click",
    east: "Mouse Right Click",
    west: "Key Escape",
    north: "Key Enter",
    dpad_up: "Volume Up",
    dpad_down: "Volume Down",
    dpad_right: "Media Play/Pause",
    right_bumper: "Alt + Tab",
    left_bumper: "Mute Audio",
  };

  const statusEl = document.getElementById("gamepad-status");
  const layerEl = document.getElementById("active-layer-readout");
  const summaryEl = document.getElementById("virtual-output-summary");
  const svgLsDot = document.getElementById("svg-ls-dot");
  const svgRsDot = document.getElementById("svg-rs-dot");
  const svgLsDz = document.getElementById("svg-ls-deadzone");
  const svgRsDz = document.getElementById("svg-rs-deadzone");

  let activeGamepad = null;

  function pollHardwareState() {
    const pressed = new Set(demoPressed);
    let lx = 0;
    let ly = 0;
    let rx = curveState.testDeflection;
    let ry = 0;
    let rt = curveState.testTrigger;

    const pads = navigator.getGamepads ? navigator.getGamepads() : [];
    let found = null;
    for (const p of pads) {
      if (p && p.connected) {
        found = p;
        break;
      }
    }
    activeGamepad = found;

    if (found) {
      found.buttons.forEach((b, i) => {
        if (b && b.pressed && STANDARD_MAP[i]) {
          pressed.add(STANDARD_MAP[i]);
        }
      });
      if (found.axes.length >= 2) {
        lx = found.axes[0] || 0;
        ly = -(found.axes[1] || 0);
      }
      if (found.axes.length >= 4) {
        rx = Math.abs(found.axes[2] || 0) > 0.02 ? found.axes[2] : rx;
        ry = -(found.axes[3] || 0);
      }
      if (found.buttons[7]) {
        rt = Math.max(rt, found.buttons[7].value || 0);
      }
    }

    return { pressed, lx, ly, rx, ry, rt };
  }

  function renderWorkbench() {
    const { pressed, lx, ly, rx, ry, rt } = pollHardwareState();

    if (statusEl) {
      if (activeGamepad) {
        statusEl.textContent = `CONNECTED: ${activeGamepad.id.slice(0, 44).toUpperCase()}`;
        statusEl.classList.add("connected");
      } else {
        statusEl.textContent = "NO HARDWARE DETECTED \u00b7 INTERACTIVE DEMO READY";
        statusEl.classList.remove("connected");
      }
    }

    padButtons.forEach((el) => {
      const id = el.dataset.btn;
      const isDown = pressed.has(id) || (id === "right_trigger_btn" && rt > 0.15);
      el.classList.toggle("pressed", isDown);
    });

    // Update SVG stick dots & deadzone circles
    const dzRadius = Math.max(4, 42 * curveState.deadzone);
    if (svgLsDz) svgLsDz.setAttribute("r", dzRadius.toFixed(1));
    if (svgRsDz) svgRsDz.setAttribute("r", dzRadius.toFixed(1));
    if (svgLsDot) {
      svgLsDot.setAttribute("cx", (246 + lx * 32).toFixed(1));
      svgLsDot.setAttribute("cy", (284 - ly * 32).toFixed(1));
    }
    if (svgRsDot) {
      svgRsDot.setAttribute("cx", (434 + rx * 32).toFixed(1));
      svgRsDot.setAttribute("cy", (284 - ry * 32).toFixed(1));
    }

    const rMag = Math.min(1, Math.hypot(rx, ry));
    drawCurveChart(rMag);

    // Evaluate Stadia -> Xbox 360 + Shift Layer 1 preset live
    const shifted = pressed.has("assistant");
    if (layerEl) {
      layerEl.textContent = shifted
        ? "LAYER 1 \u00b7 DESKTOP & MEDIA SHIFT"
        : "LAYER 0 \u00b7 MAIN (XBOX 360)";
      layerEl.classList.toggle("shifted", shifted);
    }

    const outputs = [];
    pressed.forEach((btn) => {
      if (btn === "assistant") return;
      if (btn === "capture") {
        outputs.push("Key F12 (Screenshot)");
        return;
      }
      if (shifted && SHIFT1_NAMES[btn]) {
        outputs.push(SHIFT1_NAMES[btn]);
      } else if (XBOX_NAMES[btn]) {
        outputs.push(XBOX_NAMES[btn]);
      }
    });

    const outTrig = evalTrigger(rt);
    if (outTrig > 0.01) {
      outputs.push(
        shifted
          ? "Mouse Left Click"
          : `Xbox RT ${(outTrig * 100).toFixed(0)}%${curveState.hairTrigger ? " (Hair-Trigger)" : ""}`
      );
    }

    const outStick = evalStickMag(rMag);
    if (outStick > 0.01) {
      outputs.push(
        shifted
          ? `Mouse Move dx=${(Math.sign(rx || 1) * outStick * 18).toFixed(1)}`
          : `Xbox RS (${(outStick * 100).toFixed(0)}% via ${curveState.preset})`
      );
    }

    if (summaryEl) {
      summaryEl.textContent =
        outputs.length > 0
          ? outputs.join("  +  ")
          : shifted
            ? "Shift Layer 1 Armed \u2014 Right Stick = Mouse, A/B = Clicks"
            : "Idle \u2014 press any button or hold Assistant";
    }
  }

  // Smooth RAF loop only while a real gamepad is connected; immediate updates on UI interaction
  let rafId = null;
  function tickLoop() {
    renderWorkbench();
    if (activeGamepad) {
      rafId = requestAnimationFrame(tickLoop);
    } else {
      rafId = null;
    }
  }

  window.addEventListener("gamepadconnected", () => {
    if (!rafId) rafId = requestAnimationFrame(tickLoop);
  });
  window.addEventListener("gamepaddisconnected", () => {
    renderWorkbench();
  });

  renderWorkbench();
})();
