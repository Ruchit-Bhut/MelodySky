/// The page the phone serves to the computer. Self contained, no requests
/// besides its own to the phone.
const transferPage = r'''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>MelodySky · Wi-Fi transfer</title>
<style>
  body { margin: 0; background: #F7F5F0; color: #1B1D22;
         font: 16px/1.5 system-ui, sans-serif; }
  main { max-width: 640px; margin: 0 auto; padding: 32px 20px; }
  h1 { font-size: 28px; font-weight: 800; letter-spacing: -0.5px; margin: 0 0 4px; }
  p { margin: 0 0 20px; color: #5F6470; }
  input[type=text], input[type=password] { font: inherit; width: 100%; box-sizing: border-box;
         padding: 12px; border: 1px solid #E2DDD3; border-radius: 12px; background: #FFF;
         color: inherit; margin: 4px 0 16px; }
  #pin { font-size: 32px; letter-spacing: 12px; text-align: center; }
  button { font: inherit; font-weight: 600; border: 0; border-radius: 12px; padding: 12px 20px;
         background: #1B1D22; color: #F7F5F0; cursor: pointer; }
  #drop { border: 2px dashed #5F6470; border-radius: 12px; padding: 48px 20px;
         text-align: center; background: #FFF; }
  #drop.over { border-style: solid; background: #EFEBE3; }
  ul { list-style: none; padding: 0; }
  li { background: #FFF; border: 1px solid #E2DDD3; border-radius: 12px; padding: 12px;
       margin-top: 8px; overflow-wrap: anywhere; }
  progress { width: 100%; height: 6px; appearance: none; border: 0; }
  progress::-webkit-progress-bar { background: #EFEBE3; }
  progress::-webkit-progress-value { background: #DD5A2B; }
  progress::-moz-progress-bar { background: #DD5A2B; }
  .note { font-size: 14px; color: #5F6470; }
  .failed { color: #D93F3F; }
  [hidden] { display: none; }
</style>
</head>
<body>
<main>
  <h1>MelodySky</h1>
  <p>Send music from this computer to your phone.</p>

  <form id="login">
    <label for="pin">PIN shown on your phone</label>
    <input id="pin" type="password" inputmode="numeric" maxlength="4" autocomplete="off" required>
    <button>Connect</button>
    <p class="failed" id="loginError" role="alert"></p>
  </form>

  <section id="upload" hidden>
    <label for="folder">Folder name (optional)</label>
    <input id="folder" type="text" maxlength="60" placeholder="Saved in Music/MelodySky">
    <div id="drop">
      <p>Drop songs here</p>
      <button type="button" id="choose">Choose files</button>
      <input id="files" type="file" multiple hidden
             accept=".mp3,.m4a,.aac,.flac,.wav,.ogg,.opus">
      <p class="note">mp3, m4a, aac, flac, wav, ogg, opus · up to 500 MB each</p>
    </div>
    <ul id="list" aria-live="polite"></ul>
  </section>
</main>
<script>
"use strict";
const $ = id => document.getElementById(id);
const types = /\.(mp3|m4a|aac|flac|wav|ogg|opus)$/i;
const limit = 500 * 1024 * 1024;
const queue = [];
let token = "", running = 0;

$("login").onsubmit = async event => {
  event.preventDefault();
  $("loginError").textContent = "";
  try {
    const response = await fetch("/auth", { method: "POST", body: $("pin").value });
    const text = await response.text();
    if (!response.ok) { $("loginError").textContent = text; return; }
    token = text;
    $("login").hidden = true;
    $("upload").hidden = false;
    pump();
  } catch (e) {
    $("loginError").textContent = "Cannot reach the phone. Is transfer still open?";
  }
};

function row(name) {
  const item = document.createElement("li");
  const title = document.createElement("div");
  const bar = document.createElement("progress");
  const note = document.createElement("div");
  title.textContent = name;
  note.className = "note";
  bar.max = 1;
  bar.value = 0;
  item.append(title, bar, note);
  $("list").append(item);
  return { bar, note };
}

function fail(view, message) {
  view.note.textContent = "Failed: " + message;
  view.note.className = "note failed";
}

function add(files) {
  for (const file of files) {
    const view = row(file.name);
    if (!types.test(file.name)) fail(view, "not an audio file");
    else if (file.size > limit) fail(view, "larger than 500 MB");
    else if (file.size === 0) fail(view, "the file is empty");
    else {
      view.note.textContent = "Waiting";
      queue.push({ file, view, folder: $("folder").value });
    }
  }
  pump();
}

// Three at a time keeps the phone responsive.
function pump() {
  while (token && running < 3 && queue.length) send(queue.shift());
}

function send(job) {
  running++;
  const request = new XMLHttpRequest();
  const query = new URLSearchParams({ name: job.file.name, folder: job.folder });
  request.open("POST", "/upload?" + query);
  request.setRequestHeader("X-Token", token);
  request.upload.onprogress = event => {
    if (!event.lengthComputable) return;
    job.view.bar.value = event.loaded / event.total;
    job.view.note.textContent = event.loaded < event.total
      ? Math.round(100 * event.loaded / event.total) + "%" : "Saving…";
  };
  const done = () => { running--; pump(); };
  request.onload = () => {
    if (request.status === 200) {
      job.view.bar.value = 1;
      job.view.note.textContent = "Saved as " + request.responseText;
    } else if (request.status === 401) {
      // The phone restarted the transfer, so it has a new PIN.
      token = "";
      queue.unshift(job);
      job.view.bar.value = 0;
      job.view.note.textContent = "Waiting for the new PIN";
      $("login").hidden = false;
      $("upload").hidden = true;
    } else {
      fail(job.view, request.responseText || "error " + request.status);
    }
    done();
  };
  request.onerror = () => { fail(job.view, "connection lost"); done(); };
  request.send(job.file);
}

$("choose").onclick = () => $("files").click();
$("files").onchange = () => { add($("files").files); $("files").value = ""; };
// A file dropped beside the zone would otherwise replace this page.
for (const type of ["dragover", "drop"]) addEventListener(type, e => e.preventDefault());
$("drop").ondragover = () => $("drop").classList.add("over");
$("drop").ondragleave = () => $("drop").classList.remove("over");
$("drop").ondrop = event => {
  $("drop").classList.remove("over");
  add(event.dataTransfer.files);
};
addEventListener("beforeunload", e => { if (running) e.preventDefault(); });
</script>
</body>
</html>
''';
