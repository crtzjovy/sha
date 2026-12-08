import Foundation

// ---------- the page a PC sees ----------
extension ShareServer {
    func pcPage() -> String {
        var rows = ""
        for f in files {
            let link = "f/\(f.id)/" + (f.name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? "song")
            rows += "<tr><td><input type=\"checkbox\" checked></td><td>\(esc(f.title))</td><td class=\"muted\">\(esc(f.artist))</td><td class=\"muted\">\(sizeText(f.size))</td><td><a href=\"\(link)\" download>Download</a></td></tr>\n"
        }
        let songs = files.isEmpty ? "<p class=\"muted\">No songs are being shared right now.</p>" : #"""
        <div class="tools"><input id="find" type="search" placeholder="Search songs" oninput="find(this.value)"><button id="get" onclick="get()"></button></div>
        <table><thead><tr><th><input id="every" type="checkbox" checked onchange="every(this.checked)"></th><th>Title</th><th>Artist</th><th>Size</th><th></th></tr></thead>
        <tbody>
        \#(rows)</tbody></table>
        <p class="muted">If your browser asks whether this page may download several files, choose Allow.</p>
        """#
        let send = allowReceive ? #"""
        <h2>Send to your phone</h2>
        <label id="drop">Drag songs from your PC and drop them here<br><span class="muted">or click to choose files</span>
        <input type="file" accept="audio/*,video/mp4,.mp3,.m4a,.wav,.aac,.flac,.aif,.aiff,.caf,.mp4,.m4v,.mov" multiple hidden onchange="send(this.files);this.value=''"></label>
        <div id="log"></div>
        """# : ""
        return #"""
        <!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
        <title>Vyrel Share</title>
        <style>
        body{font-family:"Segoe UI",-apple-system,Roboto,Helvetica,Arial,sans-serif;background:#000;color:#fff;padding:24px;max-width:960px;margin:auto}
        h1{font-size:28px;margin:6px 0 2px}h1 i{color:#e5283b;font-style:normal}h2{font-size:19px;margin:30px 0 12px}
        .muted{color:#b3b3b3}a{color:#e5283b;font-weight:700;text-decoration:none}
        .tools{display:flex;gap:12px;margin-bottom:10px}
        #find{flex:1;background:#121212;border:1px solid #242424;border-radius:10px;color:#fff;padding:10px 14px;font-size:15px}
        button{background:#e5283b;color:#fff;border:0;border-radius:22px;padding:10px 20px;font-size:15px;font-weight:700;cursor:pointer}button:disabled{opacity:.4;cursor:default}
        input[type=checkbox]{accent-color:#e5283b}
        table{width:100%;border-collapse:collapse;font-size:14px}th,td{text-align:left;padding:9px 10px;border-bottom:1px solid #242424}th{color:#b3b3b3;font-weight:600}tbody tr:hover{background:#121212}
        #drop{display:block;text-align:center;border:2px dashed #555;border-radius:14px;padding:34px;cursor:pointer;line-height:1.9}#drop.over{border-color:#e5283b;background:#1a0a0c}
        .row{background:#121212;border-radius:10px;padding:10px 12px;margin:6px 0;font-size:14px}.bar{height:5px;background:#242424;border-radius:3px;margin-top:6px}.bar i{display:block;height:5px;width:0;background:#e5283b;border-radius:3px}
        </style></head><body>
        <h1><i>Vyrel</i> Share</h1><div class="muted">Music from your phone</div>
        <h2>Songs on your phone</h2>
        \#(songs)
        \#(send)
        <script>
        function rows(){return [].slice.call(document.querySelectorAll('tbody tr'))}
        function shown(){return rows().filter(function(r){return !r.hidden})}
        function picked(){return shown().filter(function(r){return r.querySelector('input').checked})}
        function count(){var b=document.getElementById('get');if(!b)return;var n=picked().length;
          b.textContent='Download selected ('+n+')';b.disabled=!n;
          document.getElementById('every').checked=n>0&&n==shown().length}
        function every(on){shown().forEach(function(r){r.querySelector('input').checked=on});count()}
        function find(q){q=q.toLowerCase();rows().forEach(function(r){r.hidden=(r.cells[1].textContent+' '+r.cells[2].textContent).toLowerCase().indexOf(q)<0});count()}
        function get(){picked().forEach(function(r,i){setTimeout(function(){r.querySelector('a').click()},i*900)})}
        document.addEventListener('change',count);count();

        var ok=/\.(mp3|m4a|wav|aac|flac|aif|aiff|caf|mp4|m4v|mov)$/i,queue=Promise.resolve();
        function up(f){return new Promise(function(res){
          var r=document.createElement('div');r.className='row';r.innerHTML='<span></span><div class="bar"><i></i></div>';
          r.firstChild.textContent=f.name;document.getElementById('log').appendChild(r);
          if(!ok.test(f.name)){r.firstChild.textContent=f.name+' - not a supported music or video file';res();return}
          var x=new XMLHttpRequest();x.open('PUT','up?name='+encodeURIComponent(f.name));
          x.upload.onprogress=function(e){if(e.lengthComputable)r.querySelector('i').style.width=(e.loaded/e.total*100)+'%'};
          x.onload=function(){r.firstChild.textContent=f.name+(x.status==200?' - sent':' - '+x.responseText);if(x.status==200)r.querySelector('i').style.width='100%';res()};
          x.onerror=function(){r.firstChild.textContent=f.name+' - failed';res()};
          x.send(f)})}
        function send(list){[].slice.call(list).forEach(function(f){queue=queue.then(function(){return up(f)})})}

        var drop=document.getElementById('drop');
        // stop the browser opening a file that is dropped on the page
        document.addEventListener('dragover',function(e){e.preventDefault();if(drop)drop.classList.toggle('over',drop.contains(e.target))});
        document.addEventListener('drop',function(e){e.preventDefault();if(!drop)return;drop.classList.remove('over');if(drop.contains(e.target))send(e.dataTransfer.files)});
        </script></body></html>
        """#
    }
}
