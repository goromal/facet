import QtQuick
import Quickshell
import Quickshell.Io

// A small quadrotor, seen in profile, that follows the pointer around the desktop.
//
// It lives inside the wallpaper surface (the compositor's background layer), so it is
// always behind windows, and it only hears about the pointer while the pointer is over
// bare desktop. When the pointer arrives it spins up and lifts off its pad; while
// flying a PID controller chases a point just below-right of the pointer, limited in
// acceleration and speed, with first-order actuator lag (so the motion is second-order:
// it overshoots a little and settles). It banks into its acceleration and yaws a little
// toward its travel, drawn as a small 3D model from a slightly raised camera, so a
// bank shows the top of the airframe. When the pointer leaves it flies home, descends
// and spins down. Right-clicking the desktop moves the home pad (remembered across
// logins). It leaves a thin trail in the alert color that fades over a few seconds. Once landed and
// the trail has faded, nothing animates or repaints, so a parked drone costs nothing.
Item {
    id: root

    property point pointer: Qt.point(0, 0)
    property bool pointerPresent: false

    // Where the drone hovers relative to the pointer, so it doesn't hide it.
    readonly property point offset: Qt.point(40, 26)

    // Controller and vehicle limits (pixels, seconds).
    // Top speed crosses the screen in about five seconds; it can reach it in under one.
    readonly property real kp: 6
    readonly property real ki: 0.8
    readonly property real kd: 4.5
    readonly property real integralLimit: 60
    readonly property real maxSpeed: width / 4.6
    readonly property real maxAccel: maxSpeed * 1.6
    readonly property real actuatorLag: 0.1
    readonly property real maxBank: 30 // degrees at full sideways acceleration
    readonly property real maxYaw: 24 // degrees, turned toward the direction of travel
    readonly property real lift: 22 // pixels the drone rises off its pad

    // Phase durations.
    readonly property real spinUpTime: 0.45
    readonly property real climbTime: 0.45
    readonly property real descendTime: 0.6
    readonly property real spinDownTime: 0.8

    // Home pad, as a fraction of the screen so it survives resolution changes.
    property real homeFx: 0.8
    property real homeFy: 0.82
    readonly property real homeX: homeFx * width
    readonly property real homeY: homeFy * height

    // State. (px, py) is the point on the ground under the drone: its pad when landed.
    property string phase: "landed" // landed, spinup, climb, flying, homing, descend, spindown
    property real px: homeX
    property real py: homeY
    property real vx: 0
    property real vy: 0
    property real ax: 0
    property real ay: 0
    property real ix: 0
    property real iy: 0
    property real altitude: 0 // 0 on the ground, 1 at flying height
    property real rotor: 0 // rotor speed, 0..1
    property real rotorAngle: 0
    property real flightTime: 0
    property real clock: 0

    // Trail: recent points along the flight, oldest first, fading over trailLife.
    readonly property real trailLife: 3
    readonly property real trailStep: 0.04
    property var trail: []
    property int trailCount: 0
    property real lastSample: -1

    readonly property bool airborne: altitude > 0
    readonly property real bank: Math.max(-1, Math.min(1, ax / maxAccel)) * maxBank
    readonly property real yaw: Math.tanh(vx / (0.5 * maxSpeed)) * maxYaw

    function setHome(x, y) {
        homeFx = Math.max(0, Math.min(1, x / width));
        homeFy = Math.max(0, Math.min(1, y / height));
        homeFile.setText(JSON.stringify({ x: homeFx, y: homeFy }));
        padPulse.restart();
    }

    // Sent home by a left-click: stays on its pad until the next one.
    property bool recalled: false
    readonly property bool wantsToFly: pointerPresent && !recalled

    function toggleRecall() {
        recalled = !recalled;
    }

    onWantsToFlyChanged: {
        ix = iy = 0; // new target
        if (wantsToFly) {
            if (phase === "landed" || phase === "spindown") phase = "spinup";
            else if (phase === "descend" || phase === "homing") phase = "climb";
        } else {
            if (phase === "spinup") phase = "spindown";
            else if (phase === "climb" || phase === "flying") phase = "homing";
        }
    }

    // A parked drone follows its pad.
    onHomeXChanged: if (phase === "landed") px = homeX
    onHomeYChanged: if (phase === "landed") py = homeY

    FileView {
        id: homeFile

        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/facet/drone-home.json"
        printErrors: false
        onLoaded: {
            try {
                const h = JSON.parse(text());
                root.homeFx = h.x;
                root.homeFy = h.y;
            } catch (e) {}
        }
    }

    function clamp(v, lo, hi) {
        return Math.max(lo, Math.min(hi, v));
    }

    function step(dt) {
        dt = Math.min(dt, 0.05);

        // Rotors and altitude by phase.
        const spinning = phase !== "spindown" && phase !== "landed";
        rotor = clamp(rotor + (spinning ? dt / spinUpTime : -dt / spinDownTime), 0, 1);
        if (phase === "spinup" && rotor >= 1) phase = "climb";
        if (phase === "climb") {
            altitude = clamp(altitude + dt / climbTime, 0, 1);
            if (altitude >= 1) phase = "flying";
        }
        if (phase === "homing" && Math.hypot(homeX - px, homeY - py) < 5 && Math.hypot(vx, vy) < 25)
            phase = "descend";
        if (phase === "descend") {
            altitude = clamp(altitude - dt / descendTime, 0, 1);
            if (altitude <= 0) phase = "spindown";
        }
        if (phase === "spindown" && rotor <= 0) phase = "landed";
        rotorAngle = (rotorAngle + rotor * dt * 2600) % 360;
        flightTime = (flightTime + dt) % 1;
        clock += dt;

        if (!airborne) {
            vx = vy = ax = ay = ix = iy = 0;
            return;
        }

        // Chase the pointer while it's here; otherwise fly home (and hold there to land).
        const chasing = phase === "flying" || phase === "climb";
        const tx = chasing ? clamp(pointer.x + offset.x, 30, width - 30) : homeX;
        const ty = chasing ? clamp(pointer.y + offset.y + lift, 60, height - 10) : homeY;
        const ex = tx - px, ey = ty - py;
        // Integrate only near the target, so a long transit doesn't wind it up.
        if (Math.hypot(ex, ey) < 40) {
            ix = clamp(ix + ex * dt, -integralLimit, integralLimit);
            iy = clamp(iy + ey * dt, -integralLimit, integralLimit);
        }
        let cx = kp * ex + ki * ix - kd * vx;
        let cy = kp * ey + ki * iy - kd * vy;
        const c = Math.hypot(cx, cy);
        if (c > maxAccel) {
            cx *= maxAccel / c;
            cy *= maxAccel / c;
        }

        // The airframe can't change thrust instantly.
        ax += (cx - ax) * dt / actuatorLag;
        ay += (cy - ay) * dt / actuatorLag;

        vx += ax * dt;
        vy += ay * dt;
        const v = Math.hypot(vx, vy);
        if (v > maxSpeed) {
            vx *= maxSpeed / v;
            vy *= maxSpeed / v;
        }
        px = clamp(px + vx * dt, 20, width - 20);
        py = clamp(py + vy * dt, 40, height);
    }

    // Samples the drone's position into the trail, drops points older than trailLife
    // and lays the segments between them (the newest one reaches the drone itself).
    function updateTrail() {
        const pts = trail;
        while (pts.length > 0 && clock - pts[0].t > trailLife) pts.shift();
        const head = { x: px, y: py - lift * altitude - 10, t: clock };
        if (airborne && clock - lastSample >= trailStep) {
            pts.push(head);
            lastSample = clock;
        }
        trailCount = pts.length;
        for (let i = 0; i < trailSegments.count; i++) {
            const seg = trailSegments.itemAt(i);
            const a = pts[i];
            const b = i + 1 < pts.length ? pts[i + 1] : (a && airborne ? head : null);
            if (!a || !b) {
                seg.visible = false;
                continue;
            }
            const dx = b.x - a.x, dy = b.y - a.y;
            seg.x = a.x;
            seg.y = a.y - seg.height / 2;
            seg.width = Math.hypot(dx, dy);
            seg.rotation = Math.atan2(dy, dx) * 180 / Math.PI;
            seg.opacity = 0.75 * (1 - (clock - a.t) / trailLife);
            seg.visible = seg.width > 0.3;
        }
    }

    // Runs while the drone is off its pad, and after landing until the trail fades.
    FrameAnimation {
        running: root.phase !== "landed" || root.trailCount > 0
        onTriggered: {
            root.step(frameTime);
            root.updateTrail();
            drone.requestPaint();
        }
    }

    // Canvases don't track the colors they were painted with.
    Connections {
        target: Theme
        function onPaletteChanged() {
            for (const canvas of [pad, ripple1, ripple2, drone]) canvas.requestPaint();
        }
    }

    // Home pad: a flat accent-colored ring with an H, seen from the same raised camera.
    Canvas {
        id: pad

        width: 56
        height: 20
        x: root.homeX - width / 2
        y: root.homeY - height / 2
        opacity: 0.7

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.translate(28, 10);
            ctx.scale(1, 0.28);
            ctx.lineWidth = 3;
            ctx.strokeStyle = "rgba(0, 0, 0, 0.8)";
            ctx.beginPath();
            ctx.arc(0, 0, 25, 0, 2 * Math.PI);
            ctx.stroke();
            ctx.lineWidth = 1.5;
            ctx.strokeStyle = Theme.css(Theme.accent);
            ctx.stroke();
            ctx.fillStyle = Theme.css(Theme.accent, 0.15);
            ctx.fill();
            ctx.lineWidth = 3;
            ctx.beginPath();
            ctx.moveTo(-8, -14); ctx.lineTo(-8, 14);
            ctx.moveTo(8, -14); ctx.lineTo(8, 14);
            ctx.moveTo(-8, 0); ctx.lineTo(8, 0);
            ctx.stroke();
        }
    }

    // When the pad moves: it fades in while two rings ripple outward from it.
    component Ripple: Canvas {
        property real grow: 0

        width: 200
        height: 60
        x: root.homeX - width / 2
        y: root.homeY - height / 2
        scale: 0.28 + 0.72 * grow
        opacity: grow > 0 && grow < 1 ? 1 - grow : 0
        visible: opacity > 0

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.translate(100, 30);
            ctx.scale(1, 0.28);
            ctx.beginPath();
            ctx.arc(0, 0, 96, 0, 2 * Math.PI);
            ctx.lineWidth = 7;
            ctx.strokeStyle = "rgba(0, 0, 0, 0.7)";
            ctx.stroke();
            ctx.lineWidth = 4;
            ctx.strokeStyle = Theme.css(Theme.accent);
            ctx.stroke();
        }
    }

    Ripple { id: ripple1 }

    Ripple { id: ripple2 }

    SequentialAnimation {
        id: padPulse

        NumberAnimation { target: pad; property: "opacity"; from: 0; to: 0.7; duration: 120 }
        ParallelAnimation {
            NumberAnimation { target: ripple1; property: "grow"; from: 0; to: 1; duration: 650; easing.type: Easing.OutCubic }
            SequentialAnimation {
                PauseAnimation { duration: 160 }
                NumberAnimation { target: ripple2; property: "grow"; from: 0; to: 1; duration: 650; easing.type: Easing.OutCubic }
            }
        }
    }

    // The trail's segments: plain items repositioned each frame, so it costs no repaint.
    Repeater {
        id: trailSegments

        model: Math.ceil(root.trailLife / root.trailStep) + 1

        Rectangle {
            height: 1.5
            color: Theme.alert
            antialiasing: true
            transformOrigin: Item.Left
            visible: false
        }
    }

    // Ground shadow under the drone, fading as it climbs.
    Rectangle {
        width: 44
        height: 7
        radius: 3.5
        x: root.px - width / 2
        y: root.py - height / 2
        color: "black"
        opacity: 0.35 * (1 - 0.85 * root.altitude)
        scale: 1 - 0.3 * root.altitude
        visible: opacity > 0.02
    }

    // The drone itself: a small 3D model, projected and painted each frame it flies.
    Canvas {
        id: drone

        readonly property real size: 96

        width: size
        height: size
        x: root.px - size / 2
        y: root.py - root.lift * root.altitude - size / 2 - 10

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.translate(size / 2, size / 2);
            ctx.lineJoin = "round";
            ctx.lineCap = "round";

            // Body frame: x toward the nose (screen right), y up, z toward the viewer.
            // Yaw about y, bank about the view axis, then view from slightly above;
            // d is depth toward the camera, for drawing far parts first.
            const deg = Math.PI / 180;
            const yaw = root.yaw * deg, bank = -root.bank * deg, elev = 16 * deg;
            const cyw = Math.cos(yaw), syw = Math.sin(yaw);
            const cb = Math.cos(bank), sb = Math.sin(bank);
            const ce = Math.cos(elev), se = Math.sin(elev);
            function P(x, y, z) {
                const x1 = x * cyw + z * syw, z1 = -x * syw + z * cyw;
                const x2 = x1 * cb - y * sb, y2 = x1 * sb + y * cb;
                return { x: x2, y: -(y2 * ce - z1 * se), d: z1 * ce + y2 * se };
            }
            function poly(pts, fill, stroke, w) {
                ctx.beginPath();
                ctx.moveTo(pts[0].x, pts[0].y);
                for (let i = 1; i < pts.length; i++) ctx.lineTo(pts[i].x, pts[i].y);
                ctx.closePath();
                if (fill) {
                    ctx.fillStyle = fill;
                    ctx.fill();
                }
                if (stroke) {
                    ctx.strokeStyle = stroke;
                    ctx.lineWidth = w;
                    ctx.stroke();
                }
            }
            function line(a, b, w, col) {
                ctx.strokeStyle = col;
                ctx.lineWidth = w;
                ctx.beginPath();
                ctx.moveTo(a.x, a.y);
                ctx.lineTo(b.x, b.y);
                ctx.stroke();
            }
            function outlined(a, b, w) {
                line(a, b, w + 2.6, "rgba(0, 0, 0, 1)");
                line(a, b, w, "rgba(255, 255, 255, 1)");
            }

            const black = "rgba(0, 0, 0, 1)";
            const white = "rgba(255, 255, 255, 1)";
            const accent = Theme.css(Theme.accent);
            const reach = 20;
            const spin = root.rotorAngle * deg;
            const parts = [];

            // Arms, motors and rotors at the four corners of the X.
            [[1, 1], [1, -1], [-1, -1], [-1, 1]].forEach(([fx, fz], i) => {
                const mx = fx * reach, mz = fz * reach;
                const hub = P(mx, 2, mz), can = P(mx, 6, mz), shaft = P(mx, 7, mz);
                parts.push({
                    d: hub.d,
                    draw: () => {
                        outlined(P(fx * 6, 1, fz * 4), hub, 2.2);
                        line(hub, can, 6, black);
                        line(hub, can, 3.6, accent);
                        // Rotor disc, brighter as it spins up.
                        if (root.rotor > 0.05) {
                            const disc = [];
                            for (let k = 0; k < 20; k++) {
                                const a = k / 20 * 2 * Math.PI;
                                disc.push(P(mx + 13 * Math.cos(a), 7, mz + 13 * Math.sin(a)));
                            }
                            poly(disc, Theme.css(Theme.accent, 0.1 + 0.25 * root.rotor), Theme.css(Theme.accent, 0.5 * root.rotor), 1);
                        }
                        // Two blades; neighbours counter-rotate.
                        const a = (i % 2 === 0 ? 1 : -1) * spin + i;
                        const alpha = 1 - 0.7 * root.rotor;
                        for (const k of [0, Math.PI]) {
                            const tip = P(mx + 12 * Math.cos(a + k), 7, mz + 12 * Math.sin(a + k));
                            line(shaft, tip, 3.4, `rgba(0, 0, 0, ${alpha})`);
                            line(shaft, tip, 1.6, `rgba(255, 255, 255, ${alpha})`);
                        }
                    }
                });
            });

            // Landing skids.
            for (const fz of [1, -1]) {
                const a = P(-9, -10, fz * 7), b = P(9, -10, fz * 7);
                parts.push({
                    d: (a.d + b.d) / 2,
                    draw: () => {
                        outlined(P(-5, -2, fz * 5), P(-6, -10, fz * 7), 1.6);
                        outlined(P(5, -2, fz * 5), P(6, -10, fz * 7), 1.6);
                        outlined(a, b, 1.8);
                    }
                });
            }

            // Hull: a box, drawing only the faces turned toward the camera.
            const hx = 11, hy0 = -3, hy1 = 4, hz = 7;
            const v = [
                P(-hx, hy0, -hz), P(hx, hy0, -hz), P(hx, hy0, hz), P(-hx, hy0, hz),
                P(-hx, hy1, -hz), P(hx, hy1, -hz), P(hx, hy1, hz), P(-hx, hy1, hz)
            ];
            const faces = [
                [[4, 7, 6, 5], 0.95], // top
                [[0, 1, 2, 3], 0.35], // bottom
                [[3, 2, 6, 7], 0.65], // side toward the viewer
                [[1, 0, 4, 5], 0.65], // far side
                [[2, 1, 5, 6], 0.8], // nose
                [[0, 3, 7, 4], 0.5] // tail
            ];
            parts.push({
                d: P(0, 0, 0).d,
                draw: () => {
                    const c = Theme.accent;
                    for (const [idx, light] of faces) {
                        const q = idx.map(k => v[k]);
                        const area = (q[1].x - q[0].x) * (q[2].y - q[0].y) - (q[1].y - q[0].y) * (q[2].x - q[0].x);
                        if (area <= 0) continue;
                        poly(q, Theme.css(Qt.rgba(c.r * light, c.g * light, c.b * light, 1)), black, 1.4);
                    }
                    // Canopy: a white wedge on top toward the nose.
                    poly([P(1, hy1, -4), P(9, hy1, -3), P(9, hy1, 3), P(1, hy1, 4), P(4, hy1 + 3, 0)], white, black, 1);
                    // Lights: accent at the nose, alert at the tail (blinking in flight).
                    for (const fz of [-1, 1]) {
                        const n = P(hx + 0.5, 0.5, fz * 4.5);
                        ctx.fillStyle = accent;
                        ctx.beginPath();
                        ctx.arc(n.x, n.y, 1.6, 0, 2 * Math.PI);
                        ctx.fill();
                        if (!root.airborne || root.flightTime < 0.5) {
                            const t = P(-hx - 0.5, 0.5, fz * 4.5);
                            ctx.fillStyle = Theme.css(Theme.alert);
                            ctx.beginPath();
                            ctx.arc(t.x, t.y, 1.6, 0, 2 * Math.PI);
                            ctx.fill();
                        }
                    }
                }
            });

            parts.sort((a, b) => a.d - b.d);
            for (const p of parts) p.draw();
        }
    }
}
