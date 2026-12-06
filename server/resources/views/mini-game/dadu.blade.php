<!DOCTYPE html>
<html lang="id">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no">
<title>{{ $game['title'] }}</title>
<style>
  :root { color-scheme: dark; }
  * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
  body {
    margin: 0; min-height: 100vh; padding: 18px 16px 28px;
    font-family: -apple-system, "Segoe UI", Roboto, sans-serif; color: #f4f1ff;
    background: radial-gradient(120% 90% at 50% 0%, #2b1a52 0%, #150d2b 55%, #0b0718 100%);
    display: flex; flex-direction: column; align-items: center; gap: 14px;
  }
  .bar { width: 100%; display: flex; justify-content: space-between; align-items: center; font-size: 13px; }
  .who { opacity: .7; max-width: 55%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .coin { display: flex; align-items: center; gap: 6px; font-weight: 800; font-size: 15px; }
  .coin span { color: #ffd75e; }
  .stage {
    width: 100%; border-radius: 22px; padding: 20px 16px;
    background: linear-gradient(180deg, rgba(255,255,255,.08), rgba(255,255,255,.02));
    border: 1px solid rgba(255,255,255,.1);
    box-shadow: 0 18px 40px rgba(0,0,0,.45);
    display: flex; flex-direction: column; align-items: center; gap: 16px;
  }
  .die {
    width: 108px; height: 108px; border-radius: 22px;
    background: linear-gradient(160deg, #ffffff, #d9d3ff);
    box-shadow: 0 10px 26px rgba(120,80,255,.45), inset 0 -6px 0 rgba(0,0,0,.08);
    display: grid; grid-template-columns: repeat(3, 1fr); grid-template-rows: repeat(3, 1fr);
    padding: 14px; gap: 4px; transition: transform .18s ease;
  }
  .die.roll { transform: rotate(8deg) scale(.94); }
  .pip { border-radius: 50%; background: #1b1035; opacity: 0; }
  .pip.on { opacity: 1; }
  .result { min-height: 44px; text-align: center; font-size: 15px; line-height: 1.35; }
  .result b { font-size: 20px; }
  .win { color: #4be08a; }
  .lose { color: #ff7a90; }
  .label { font-size: 12px; letter-spacing: .12em; text-transform: uppercase; opacity: .55; align-self: flex-start; }
  .picks { display: grid; grid-template-columns: repeat(6, 1fr); gap: 8px; width: 100%; }
  .pick {
    padding: 12px 0; border-radius: 14px; border: 1px solid rgba(255,255,255,.14);
    background: rgba(255,255,255,.05); color: #f4f1ff; font-size: 17px; font-weight: 700;
    transition: all .15s ease;
  }
  .pick.sel { background: linear-gradient(180deg, #8a5cff, #5a2ee0); border-color: #b79bff; box-shadow: 0 8px 18px rgba(120,60,255,.5); }
  .amounts { display: flex; gap: 8px; width: 100%; }
  .chip {
    flex: 1; padding: 10px 0; border-radius: 12px; font-size: 13px; font-weight: 700;
    border: 1px solid rgba(255,255,255,.14); background: rgba(255,255,255,.05); color: #f4f1ff;
  }
  .chip.sel { background: rgba(138,92,255,.35); border-color: #9d7bff; }
  .go {
    width: 100%; padding: 16px; border: 0; border-radius: 16px; font-size: 17px; font-weight: 800;
    color: #1a0b3a; background: linear-gradient(180deg, #ffd75e, #ffab2e);
    box-shadow: 0 12px 26px rgba(255,171,46,.35); transition: transform .12s ease, opacity .2s ease;
  }
  .go:active { transform: scale(.985); }
  .go[disabled] { opacity: .55; }
  .history { width: 100%; font-size: 12px; opacity: .65; display: flex; flex-direction: column; gap: 4px; }
  .note { font-size: 11px; opacity: .45; text-align: center; line-height: 1.5; }
</style>
</head>
<body>
  <div class="bar">
    <div class="who" id="who">Memuat…</div>
    <div class="coin">🪙 <span id="balance">0</span></div>
  </div>

  <div class="stage">
    <div class="die" id="die">
      <div class="pip"></div><div class="pip"></div><div class="pip"></div>
      <div class="pip"></div><div class="pip"></div><div class="pip"></div>
      <div class="pip"></div><div class="pip"></div><div class="pip"></div>
    </div>
    <div class="result" id="result">Pilih angka lalu tekan Main.</div>

    <div class="label">Tebak angka dadu</div>
    <div class="picks" id="picks"></div>

    <div class="label">Taruhan</div>
    <div class="amounts" id="amounts"></div>

    <button class="go" id="go">Main</button>
    <div class="history" id="history"></div>
  </div>

  <div class="note">Satu angka benar dibayar {{ $game['pay'] }}x taruhan. Undian dilakukan server.</div>

<script>
(function () {
  var base = location.pathname.replace(/\/+$/, '');
  var token = new URLSearchParams(location.search).get('token') || '';
  var game = @json($game);
  var minBet = game.min, maxBet = game.max;
  var pay = game.pay;

  var elBalance = document.getElementById('balance');
  var elWho = document.getElementById('who');
  var elDie = document.getElementById('die');
  var elResult = document.getElementById('result');
  var elGo = document.getElementById('go');
  var elPicks = document.getElementById('picks');
  var elAmounts = document.getElementById('amounts');
  var elHistory = document.getElementById('history');

  var chosenPick = null;
  var chosenAmount = Math.max(minBet, 1000);
  var busy = false;
  var rounds = [];

  function headers() {
    return { 'Accept': 'application/json', 'Content-Type': 'application/json', 'Authorization': 'Bearer ' + token };
  }

  function fmt(n) { return String(n).replace(/\B(?=(\d{3})+(?!\d))/g, '.'); }

  // Titik dadu: indeks 1..9 pada grid 3x3.
  var faces = {
    1: [5],
    2: [1, 9],
    3: [1, 5, 9],
    4: [1, 3, 7, 9],
    5: [1, 3, 5, 7, 9],
    6: [1, 3, 4, 6, 7, 9]
  };

  function drawDie(n) {
    var pips = elDie.children;
    var on = faces[n] || [];
    for (var i = 0; i < 9; i++) {
      pips[i].className = 'pip' + (on.indexOf(i + 1) >= 0 ? ' on' : '');
    }
  }

  function buildPicks() {
    game.picks.forEach(function (n) {
      var b = document.createElement('button');
      b.className = 'pick';
      b.textContent = n;
      b.onclick = function () {
        chosenPick = n;
        Array.prototype.forEach.call(elPicks.children, function (c) { c.classList.remove('sel'); });
        b.classList.add('sel');
      };
      elPicks.appendChild(b);
    });
  }

  function buildAmounts() {
    var steps = [1000, 5000, 10000, 50000].filter(function (v) { return v >= minBet && v <= maxBet; });
    steps.forEach(function (v) {
      var b = document.createElement('button');
      b.className = 'chip' + (v === chosenAmount ? ' sel' : '');
      b.textContent = fmt(v);
      b.onclick = function () {
        chosenAmount = v;
        Array.prototype.forEach.call(elAmounts.children, function (c) { c.classList.remove('sel'); });
        b.classList.add('sel');
      };
      elAmounts.appendChild(b);
    });
  }

  function renderHistory() {
    elHistory.innerHTML = '';
    rounds.slice(0, 5).forEach(function (r) {
      var row = document.createElement('div');
      row.textContent = 'Dadu ' + r.roll + ' · tebak ' + r.pick + ' · ' + (r.win > 0 ? '+' + fmt(r.win) : '-' + fmt(r.amount));
      row.style.color = r.win > 0 ? '#4be08a' : 'rgba(244,241,255,.55)';
      elHistory.appendChild(row);
    });
  }

  function spin(times, done) {
    var i = 0;
    elDie.classList.add('roll');
    var timer = setInterval(function () {
      drawDie(1 + Math.floor(Math.random() * 6));
      i++;
      if (i >= times) {
        clearInterval(timer);
        elDie.classList.remove('roll');
        done();
      }
    }, 70);
  }

  function newKey() {
    return 'dadu-' + Date.now() + '-' + Math.random().toString(36).slice(2, 10);
  }

  function play() {
    if (busy) return;
    if (chosenPick === null) {
      elResult.innerHTML = '<span class="lose">Pilih angka dadu dulu.</span>';
      return;
    }
    busy = true;
    elGo.disabled = true;
    elResult.textContent = 'Mengundi…';

    fetch(base + '/bet', {
      method: 'POST',
      headers: headers(),
      body: JSON.stringify({ amount: chosenAmount, pick: chosenPick, key: newKey() })
    }).then(function (r) { return r.json().then(function (j) { return { status: r.status, body: j }; }); })
      .then(function (res) {
        if (!res.body || !res.body.ok) {
          elResult.innerHTML = '<span class="lose">' + ((res.body && res.body.message) || 'Gagal.') + '</span>';
          return;
        }
        var d = res.body.data;
        spin(10, function () {
          drawDie(d.roll);
          if (d.win > 0) {
            elResult.innerHTML = '<b class="win">Menang ' + fmt(d.win) + ' koin</b><br>dadu ' + d.roll + ' · ' + pay + 'x taruhan';
          } else {
            elResult.innerHTML = '<b class="lose">Zonk</b><br>dadu ' + d.roll + ', tebakan ' + d.pick;
          }
          elBalance.textContent = fmt(d.balance);
          rounds.unshift({ roll: d.roll, pick: d.pick, win: d.win, amount: chosenAmount });
          renderHistory();
        });
      })
      .catch(function () {
        elResult.innerHTML = '<span class="lose">Jaringan bermasalah, coba lagi.</span>';
      })
      .then(function () {
        busy = false;
        elGo.disabled = false;
      });
  }

  elGo.onclick = play;
  buildPicks();
  buildAmounts();
  drawDie(1);

  if (!token) {
    elWho.textContent = 'Buka game dari aplikasi';
    elResult.innerHTML = '<span class="lose">Sesi tidak ditemukan. Buka game ini lewat menu Game di aplikasi.</span>';
    elGo.disabled = true;
    return;
  }

  fetch(base + '/me', { headers: headers() })
    .then(function (r) { return r.json(); })
    .then(function (j) {
      if (!j || !j.ok) {
        elWho.textContent = 'Sesi tidak valid';
        elResult.innerHTML = '<span class="lose">' + ((j && j.message) || 'Sesi tidak valid.') + '</span>';
        elGo.disabled = true;
        return;
      }
      elWho.textContent = j.data.name || 'Pemain';
      elBalance.textContent = fmt(j.data.balance);
    })
    .catch(function () {
      elWho.textContent = 'Gagal memuat saldo';
    });
})();
</script>
</body>
</html>
