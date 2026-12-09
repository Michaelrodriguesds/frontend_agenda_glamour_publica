/* Login com a digital no navegador/app instalado (WebAuthn / passkeys).
 * Ponte simples entre o app (Dart) e o navegador: troca textos JSON.
 * Nada aqui guarda senha. Só lembra o "id" da digital deste aparelho
 * (não é segredo) para o botão "Entrar com a digital" aparecer. */
(function () {
  'use strict';

  function b64uToBuf(s) {
    s = String(s).replace(/-/g, '+').replace(/_/g, '/');
    while (s.length % 4) s += '=';
    var bin = atob(s), out = new Uint8Array(bin.length);
    for (var i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
    return out.buffer;
  }
  function bufToB64u(buf) {
    var bytes = new Uint8Array(buf), bin = '';
    for (var i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
    return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  }
  function describe(list) {
    return (list || []).map(function (c) {
      var d = { type: c.type || 'public-key', id: b64uToBuf(c.id) };
      if (c.transports) d.transports = c.transports;
      return d;
    });
  }
  function store(k, v) { try { if (v === null) localStorage.removeItem(k); else localStorage.setItem(k, v); } catch (e) {} }
  function load(k) { try { return localStorage.getItem(k); } catch (e) { return null; } }

  var K_ID = 'bela_pk_id', K_EMAIL = 'bela_pk_email', K_NEVER = 'bela_pk_never';

  window.belaPasskey = {
    // O aparelho/navegador consegue usar digital (ou o desbloqueio do aparelho)?
    supported: function () {
      try {
        if (!window.isSecureContext || !window.PublicKeyCredential || !navigator.credentials) return Promise.resolve(false);
        if (!PublicKeyCredential.isUserVerifyingPlatformAuthenticatorAvailable) return Promise.resolve(false);
        return PublicKeyCredential.isUserVerifyingPlatformAuthenticatorAvailable().then(function (ok) { return !!ok; }, function () { return false; });
      } catch (e) { return Promise.resolve(false); }
    },

    // options (JSON do servidor) → resposta do cadastro (JSON)
    create: function (optionsJson) {
      return Promise.resolve().then(function () {
        var o = JSON.parse(optionsJson);
        var pk = {
          rp: o.rp,
          user: { id: b64uToBuf(o.user.id), name: o.user.name, displayName: o.user.displayName || o.user.name },
          challenge: b64uToBuf(o.challenge),
          pubKeyCredParams: o.pubKeyCredParams,
          timeout: o.timeout,
          attestation: o.attestation || 'none',
          excludeCredentials: describe(o.excludeCredentials),
          authenticatorSelection: o.authenticatorSelection
        };
        return navigator.credentials.create({ publicKey: pk }).then(function (c) {
          if (!c) throw new Error('NoCredential');
          var r = c.response;
          return JSON.stringify({
            id: c.id,
            rawId: bufToB64u(c.rawId),
            type: c.type,
            authenticatorAttachment: c.authenticatorAttachment || undefined,
            clientExtensionResults: c.getClientExtensionResults ? c.getClientExtensionResults() : {},
            response: {
              attestationObject: bufToB64u(r.attestationObject),
              clientDataJSON: bufToB64u(r.clientDataJSON),
              transports: r.getTransports ? r.getTransports() : []
            }
          });
        });
      }).catch(function (e) { throw new Error((e && e.name) || (e && e.message) || 'Erro'); });
    },

    // options (JSON do servidor) → resposta do login (JSON)
    get: function (optionsJson) {
      return Promise.resolve().then(function () {
        var o = JSON.parse(optionsJson);
        var pk = {
          challenge: b64uToBuf(o.challenge),
          rpId: o.rpId,
          timeout: o.timeout,
          userVerification: o.userVerification || 'required',
          allowCredentials: describe(o.allowCredentials)
        };
        return navigator.credentials.get({ publicKey: pk }).then(function (c) {
          if (!c) throw new Error('NoCredential');
          var r = c.response;
          return JSON.stringify({
            id: c.id,
            rawId: bufToB64u(c.rawId),
            type: c.type,
            authenticatorAttachment: c.authenticatorAttachment || undefined,
            clientExtensionResults: c.getClientExtensionResults ? c.getClientExtensionResults() : {},
            response: {
              authenticatorData: bufToB64u(r.authenticatorData),
              clientDataJSON: bufToB64u(r.clientDataJSON),
              signature: bufToB64u(r.signature),
              userHandle: r.userHandle ? bufToB64u(r.userHandle) : undefined
            }
          });
        });
      }).catch(function (e) { throw new Error((e && e.name) || (e && e.message) || 'Erro'); });
    },

    // O que este aparelho lembra (sem segredos)
    savedId:    function () { return load(K_ID); },
    savedEmail: function () { return load(K_EMAIL); },
    save:       function (id, email) { store(K_ID, id); store(K_EMAIL, email || ''); },
    clear:      function () { store(K_ID, null); store(K_EMAIL, null); },
    neverAsk:   function () { return load(K_NEVER) === '1'; },
    setNeverAsk: function (v) { store(K_NEVER, v ? '1' : null); }
  };
})();
