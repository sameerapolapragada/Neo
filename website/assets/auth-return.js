(function () {
  var params = new URLSearchParams(window.location.search);
  var code = params.get("code");
  var token = params.get("token_hash");
  if (!code && !token) return;
  var type = params.get("type") || "recovery";
  var target = "com.neo.petcompanion://auth/callback?type=" + encodeURIComponent(type);
  if (code) target += "&code=" + encodeURIComponent(code);
  if (token) target += "&token_hash=" + encodeURIComponent(token);
  var link = document.getElementById("open-neo");
  if (link) link.href = target;
  window.location.replace(target);
})();
