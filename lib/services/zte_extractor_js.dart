/// JavaScript helpers for reading ZTE H188A / H168N / WE router status
/// inside the authenticated WebView session and sending structured JSON
/// back to Flutter via the `RouterMonitor` JavaScriptChannel.
class ZteExtractorJs {
  /// Reads whatever status data is currently visible on the active router page
  /// and sends a partial/full update to Flutter via `RouterMonitor.postMessage`.
  static const String scrapeCurrentPage = r'''
(function() {
  try {
    function txt(el) { return (el ? (el.innerText || el.textContent || '') : '').replace(/\s+/g, ' ').trim(); }
    function valByLabel(labelPatterns) {
      var cells = document.querySelectorAll('td, th, span, div, label, dt');
      for (var i = 0; i < cells.length; i++) {
        var t = txt(cells[i]);
        if (!t || t.length > 60) continue;
        for (var p = 0; p < labelPatterns.length; p++) {
          if (labelPatterns[p].test(t)) {
            var next = cells[i].nextElementSibling;
            if (next) {
              var nv = txt(next);
              if (nv && nv.length < 80) return nv;
            }
          }
        }
      }
      return '';
    }
    function parsePair(str) {
      if (!str) return [0, 0];
      var m = str.match(/([0-9.]+)\s*\/\s*([0-9.]+)/);
      if (m) return [parseFloat(m[1]) || 0, parseFloat(m[2]) || 0];
      var s = str.match(/([0-9.]+)/);
      return [0, s ? (parseFloat(s[1]) || 0) : 0];
    }

    var body = txt(document.body);
    var out = { type: 'partial', url: location.href, hasLoginForm: false };

    if (document.getElementById('Frm_Password') || document.querySelector('input[type="password"]')) {
      out.hasLoginForm = true;
    }

    // Device info
    var model = valByLabel([/^Device Type$/i, /^Model$/i]);
    var sw = valByLabel([/^Software Version$/i, /^Firmware Version$/i]);
    if (model) out.model = model;
    if (sw) out.softwareVersion = sw;

    // DSL info
    var linkStatus = valByLabel([/^Link Status$/i]);
    var modulation = valByLabel([/^Modulation Type$/i]);
    var actualRate = valByLabel([/Actual Rate/i]);
    var attainableRate = valByLabel([/Attainable Rate/i]);
    var snr = valByLabel([/Noise Margin/i, /^SNR/i]);
    var att = valByLabel([/Line Attenuation/i, /Attenuation/i]);
    var crc = valByLabel([/CRC Errors/i]);
    var fec = valByLabel([/FEC Errors/i]);
    var uptime = valByLabel([/Showtime Start/i]);

    if (linkStatus) out.linkStatus = linkStatus;
    if (modulation) out.modulation = modulation;
    if (actualRate) { var ar = parsePair(actualRate); out.actualUpKbps = Math.round(ar[0]); out.actualDownKbps = Math.round(ar[1]); }
    if (attainableRate) { var atr = parsePair(attainableRate); out.attainableUpKbps = Math.round(atr[0]); out.attainableDownKbps = Math.round(atr[1]); }
    if (snr) { var sr = parsePair(snr); out.snrUpDb = sr[0]; out.snrDownDb = sr[1]; }
    if (att) { var at = parsePair(att); out.attenuationUpDb = at[0]; out.attenuationDownDb = at[1]; }
    if (crc) { var cr = parsePair(crc); out.crcUp = Math.round(cr[0]); out.crcDown = Math.round(cr[1]); }
    if (fec) { var fe = parsePair(fec); out.fecUp = Math.round(fe[0]); out.fecDown = Math.round(fe[1]); }
    if (uptime) out.uptime = uptime;

    // WLAN status
    var w24 = valByLabel([/WLAN \(2\.4GHz\)/i]);
    var ch24 = valByLabel([/Channel \(2\.4GHz\)/i]);
    var w5 = valByLabel([/WLAN \(5GHz\)/i]);
    var ch5 = valByLabel([/Channel \(5GHz\)/i]);
    if (w24) out.wifi24On = /on/i.test(w24);
    if (ch24) out.wifi24Channel = ch24.replace(/[^0-9]/g, '');
    if (w5) out.wifi5On = /on/i.test(w5);
    if (ch5) out.wifi5Channel = ch5.replace(/[^0-9]/g, '');

    // SSID & Encryption blocks
    var forms = document.querySelectorAll('form, div, table');
    for (var f = 0; f < forms.length; f++) {
      var ft = txt(forms[f]);
      if (ft.length > 500) continue;
      if (/SSID1\s*\(2\.4GHz\)/i.test(ft)) {
        var sm = ft.match(/SSID Name\s+([^\s]+)/i);
        var em = ft.match(/Encryption Type\s+([^\s]+)/i);
        if (sm) out.wifi24Ssid = sm[1];
        if (em) out.wifi24Enc = em[1];
      }
      if (/SSID5\s*\(5GHz\)/i.test(ft)) {
        var sm5 = ft.match(/SSID Name\s+([^\s]+)/i);
        var em5 = ft.match(/Encryption Type\s+([^\s]+)/i);
        if (sm5) out.wifi5Ssid = sm5[1];
        if (em5) out.wifi5Enc = em5[1];
      }
    }

    // Firewall
    if (/Enable Firewall/i.test(body)) {
      var fwOn = document.querySelector('input[type="radio"][id*="Enable"]:checked, input[type="radio"][name*="Firewall"]:checked');
      if (fwOn) {
        var ltxt = txt(fwOn.parentElement || fwOn.nextSibling);
        out.firewallOn = /on/i.test(ltxt) || fwOn.value === '1';
      }
      var anti = document.querySelector('input[type="checkbox"]');
      if (anti) out.antiHackingOn = !!anti.checked;
      if (/High/i.test(body)) out.firewallLevel = 'High';
      else if (/Low/i.test(body)) out.firewallLevel = 'Low';
    }

    // WPS
    if (/WPS Mode/i.test(body)) {
      var sel = document.querySelector('select[id*="Wps"], select[name*="Wps"]') || document.querySelectorAll('select')[1];
      if (sel && sel.value) out.wpsEnabled = !/disable|0/i.test(sel.options[sel.selectedIndex] ? sel.options[sel.selectedIndex].text : sel.value);
    }

    // Clients (works on Home Device List & Local Network -> WLAN Client Status)
    var clients = [];
    var macRe = /([0-9a-fA-F]{2}(?::[0-9a-fA-F]{2}){5})/;
    var ipRe = /\b(192\.168\.\d{1,3}\.\d{1,3}|10\.\d{1,3}\.\d{1,3}\.\d{1,3})\b/;

    // Table rows (Home page)
    var rows = document.querySelectorAll('tr');
    for (var r = 0; r < rows.length; r++) {
      var cells = rows[r].querySelectorAll('td');
      if (cells.length >= 3) {
        var rt = txt(rows[r]);
        var mm = rt.match(macRe);
        var im = rt.match(ipRe);
        if (mm && im) {
          var name = txt(cells[0]);
          if (name.length > 40 || name === mm[1]) name = 'جهاز متصل';
          clients.push({
            name: name || 'جهاز متصل',
            mac: mm[1].toUpperCase(),
            ipv4: im[1],
            band: 'Wi-Fi',
            ssid: ''
          });
        }
      }
    }

    // Client-N blocks (WLAN Client Status)
    var allText = document.body ? document.body.innerText : '';
    var parts = allText.split(/Client-\d+/i);
    if (parts.length > 1) {
      var parsedBlocks = [];
      for (var b = 1; b < parts.length; b++) {
        var blk = parts[b].substring(0, 300);
        var bMac = blk.match(macRe);
        var bIp = blk.match(ipRe);
        if (bMac) {
          var bSsid = (blk.match(/SSID\s*\n?\s*(SSID\d+)/i) || [])[1] || '';
          var bName = (blk.match(/Name\s*\n?\s*([^\n\r]+)/i) || [])[1] || 'جهاز متصل';
          var band = (bSsid === 'SSID5' || bSsid === 'SSID6') ? '5GHz' : (bSsid ? '2.4GHz' : 'Wi-Fi');
          parsedBlocks.push({
            name: bName.trim(),
            mac: bMac[1].toUpperCase(),
            ipv4: bIp ? bIp[1] : '',
            band: band,
            ssid: bSsid
          });
        }
      }
      if (parsedBlocks.length > 0) clients = parsedBlocks;
    }

    if (clients.length > 0) out.clients = clients;

    if (window.RouterMonitor && window.RouterMonitor.postMessage) {
      window.RouterMonitor.postMessage(JSON.stringify(out));
    }
    return JSON.stringify(out);
  } catch (e) {
    return JSON.stringify({ type: 'error', error: String(e) });
  }
})();
''';

  /// Clicks a top-level or sub-level menu link by visible label text.
  static String clickMenuByText(String label) {
    final safe = label.replaceAll("'", "\\'");
    return '''
(function() {
  var target = '$safe'.toLowerCase();
  var els = document.querySelectorAll('a, li, span, div, h1, button');
  for (var i = 0; i < els.length; i++) {
    var t = (els[i].innerText || els[i].textContent || '').replace(/\\s+/g, ' ').trim().toLowerCase();
    if (t === target && els[i].offsetParent !== null) {
      els[i].click();
      return 'clicked:' + t;
    }
  }
  return 'not_found:' + target;
})();
''';
  }

  /// Navigates to ZTE H188A WLAN SSID Configuration and opens the requested SSID block.
  static String openSsidConfigJs(String ssidId) {
    final safe = ssidId.replaceAll("'", "\\'");
    return '''
(function() {
  function clickText(label) {
    var target = label.toLowerCase();
    var els = document.querySelectorAll('a, li, span, h1, div');
    for (var i = 0; i < els.length; i++) {
      var t = (els[i].innerText || els[i].textContent || '').replace(/\\s+/g, ' ').trim().toLowerCase();
      if (t.indexOf(target) !== -1 && els[i].offsetParent !== null && t.length < 40) {
        els[i].click();
        return true;
      }
    }
    return false;
  }
  clickText('Local Network');
  setTimeout(function() {
    clickText('WLAN');
    setTimeout(function() {
      clickText('WLAN SSID Configuration');
      setTimeout(function() {
        clickText('$safe');
      }, 450);
    }, 450);
  }, 450);
})();
''';
  }

  /// Navigates to ZTE H188A Access Control List (MAC Filter / Whitelist).
  static String openMacFilterJs() {
    return '''
(function() {
  function clickText(label) {
    var target = label.toLowerCase();
    var els = document.querySelectorAll('a, li, span, h1, div');
    for (var i = 0; i < els.length; i++) {
      var t = (els[i].innerText || els[i].textContent || '').replace(/\\s+/g, ' ').trim().toLowerCase();
      if (t === target && els[i].offsetParent !== null) {
        els[i].click();
        return true;
      }
    }
    return false;
  }
  clickText('Local Network');
  setTimeout(function() {
    clickText('WLAN');
    setTimeout(function() {
      clickText('WLAN Advanced');
      setTimeout(function() {
        clickText('Access Control List');
      }, 500);
    }, 450);
  }, 450);
})();
''';
  }

  /// Navigates to ZTE H188A Internet -> QoS (Speed Limit / Rate Control).
  static String openQosJs() {
    return '''
(function() {
  function clickText(label) {
    var target = label.toLowerCase();
    var els = document.querySelectorAll('a, li, span, h1, div');
    for (var i = 0; i < els.length; i++) {
      var t = (els[i].innerText || els[i].textContent || '').replace(/\\s+/g, ' ').trim().toLowerCase();
      if (t === target && els[i].offsetParent !== null) {
        els[i].click();
        return true;
      }
    }
    return false;
  }
  clickText('Internet');
  setTimeout(function() {
    clickText('QoS');
  }, 500);
})();
''';
  }
}
