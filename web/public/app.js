"use strict";

// nginx entrypoint(env.sh)에서 %%API_URL%%을 실제 값으로 치환
// 미치환 시 fallback: http://localhost:8080
const _RAW_API_URL = "%%API_URL%%";
const API_URL = _RAW_API_URL.startsWith("%%") ? "http://localhost:8080" : _RAW_API_URL;

// ── 유틸 ──────────────────────────────────────────────────
const EMOJI_MAP = {
  사과: "🍎", 감귤: "🍊", 한우: "🥩", 등심: "🥩",
  달걀: "🥚", 닭가슴살: "🍗", 상추: "🥬", 돼지고기: "🥩",
  흑돼지: "🥩", 토마토: "🍅", 쌀: "🍚", 현미: "🍚",
  딸기: "🍓", 블루베리: "🫐", 꿀: "🍯", 두부: "🫘",
  브로콜리: "🥦",
};

function getEmoji(name) {
  for (const [k, v] of Object.entries(EMOJI_MAP)) {
    if (name.includes(k)) return v;
  }
  return "📦";
}

function fmtAmount(n) {
  return n.toLocaleString("ko-KR") + "원";
}

function fmtDate(s) {
  if (!s) return "";
  return s.split("T")[0];  // ISO → YYYY-MM-DD
}

function statusBadge(status) {
  const cls = { "결제완료": "badge-pending", "배송중": "badge-shipping", "배송완료": "badge-done" };
  return `<span class="badge ${cls[status] || "badge-pending"}">${status}</span>`;
}

// ── 테마 적용 ─────────────────────────────────────────────
function applyTheme(theme) {
  document.documentElement.setAttribute("data-theme", theme);
  if (theme === "green") {
    document.getElementById("badge-new").style.display = "inline";
  }
}

// ── 배송 추적 단계 렌더 ───────────────────────────────────
function renderTracking(stages) {
  if (!stages || stages.length === 0) return "";

  let html = '<div class="tracking">';
  stages.forEach((s, i) => {
    // 연결선 (두 번째 노드부터)
    if (i > 0) {
      const lineDone = stages[i - 1].done && s.done;
      html += `<div class="t-line ${lineDone ? "done" : ""}"></div>`;
    }
    html += `
      <div class="t-node ${s.done ? "done" : ""}">
        <div class="t-dot">${s.done ? "✓" : ""}</div>
        <div class="t-name">${s.stage}</div>
        ${s.at ? `<div class="t-time">${fmtDate(s.at).slice(5)}</div>` : ""}
      </div>`;
  });
  html += "</div>";
  return html;
}

// ── 주문 카드 렌더 ────────────────────────────────────────
function renderOrders(orders, ver) {
  const grid = document.getElementById("orders-grid");

  if (!orders || orders.length === 0) {
    grid.innerHTML = '<div class="empty">주문 내역이 없습니다.</div>';
    return;
  }

  grid.innerHTML = orders.map(o => `
    <div class="order-card">
      <div class="card-head">
        <span class="card-emoji">${getEmoji(o.productName)}</span>
        <div class="card-title">
          <div class="product-name">${o.productName}</div>
          <div class="order-id">${o.orderId}</div>
        </div>
        ${statusBadge(o.status)}
      </div>
      <div class="card-body">
        <div class="card-row">
          <span class="lbl">금액</span>
          <span class="val val-amount">${fmtAmount(o.amount)}</span>
        </div>
        <div class="card-row">
          <span class="lbl">주문일</span>
          <span class="val">${o.orderedAt}</span>
        </div>
        ${o.expectedArrival ? `
        <div class="card-row">
          <span class="lbl">예상 도착</span>
          <span class="val">${o.expectedArrival}</span>
        </div>` : ""}
      </div>
      ${ver.features.includes("delivery_tracking") && o.trackingStages
        ? renderTracking(o.trackingStages) : ""}
    </div>
  `).join("");
}

// ── 푸터 렌더 ─────────────────────────────────────────────
function renderFooter(meta) {
  document.getElementById("ft-version").textContent   = `v${meta.version}`;
  document.getElementById("ft-container").textContent = `Container: ${meta.containerInstanceId}`;
  const ts = meta.respondedAt.split(".")[0].replace("T", " ");
  document.getElementById("ft-responded").textContent = `Responded: ${ts}`;
}

// ── 상태 전환 헬퍼 ────────────────────────────────────────
function showLoading()   { document.getElementById("loading").style.display  = "flex"; }
function hideLoading()   { document.getElementById("loading").style.display  = "none"; }
function showError(msg)  {
  hideLoading();
  const box = document.getElementById("error-box");
  document.getElementById("error-msg").innerHTML = msg;
  box.style.display = "block";
}
function hideError()     { document.getElementById("error-box").style.display = "none"; }
function showGrid()      { document.getElementById("orders-grid").style.display = "flex"; }

// ── 메인 로직 ─────────────────────────────────────────────
async function loadOrders() {
  showLoading();
  hideError();

  try {
    // 1. 버전 조회 → 테마 결정
    const verRes = await fetch(`${API_URL}/version`);
    if (!verRes.ok) throw new Error(`/version 응답 오류: HTTP ${verRes.status}`);
    const ver = await verRes.json();
    applyTheme(ver.theme);

    // 2. 주문 목록 조회
    const ordRes = await fetch(`${API_URL}/orders?userId=3030`);
    if (!ordRes.ok) throw new Error(`/orders 응답 오류: HTTP ${ordRes.status}`);
    const { data, meta } = await ordRes.json();

    hideLoading();
    showGrid();
    renderOrders(data, ver);
    renderFooter(meta);

  } catch (e) {
    console.error(e);
    showError(
      `주문 내역을 불러올 수 없습니다.<br>
       <small style="color:#9CA3AF">${e.message}</small><br><br>
       API 서버(<code>${API_URL}</code>)가 실행 중인지 확인해주세요.`
    );
  }
}

loadOrders();
