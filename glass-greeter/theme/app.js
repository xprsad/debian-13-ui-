(function(){
  var $=function(i){return document.getElementById(i)}, inited=false, pending=null;

  function tick(){
    var d=new Date();
    $('hh').textContent=String(d.getHours()).padStart(2,'0');
    $('mm').textContent=String(d.getMinutes()).padStart(2,'0');
    $('ss').textContent=String(d.getSeconds()).padStart(2,'0');
    $('date').textContent=d.toLocaleDateString(undefined,{weekday:'long',day:'2-digit',month:'long'}).toUpperCase();
  }
  tick();
  setInterval(tick,1000);

  function net(){
    $('net').textContent=navigator.onLine?'● Online':'○ Offline';
    $('net').style.color=navigator.onLine?'':'#ff8089';
  }
  net();
  addEventListener('online',net);
  addEventListener('offline',net);

  if(navigator.getBattery){
    navigator.getBattery().then(function(b){
      function u(){
        $('bat').hidden=false;
        $('bat').textContent=(b.charging?'⚡ ':'🔋 ')+Math.round(b.level*100)+'%';
      }
      u();
      b.addEventListener('levelchange',u);
      b.addEventListener('chargingchange',u);
    }).catch(function(){});
  }

  $('toggle-pw').addEventListener('click',function(){
    var p=$('password'), show=p.type==='password';
    p.type=show?'text':'password';
    p.focus();
  });

  function msg(t){$('msg').textContent=t||''}
  function busy(b){
    $('go').disabled=b;
    $('go').querySelector('span').textContent=b?'Unlocking…':'Unlock';
  }

  function init(){
    if(inited)return;
    var L=window.lightdm;
    if(!L)return;
    inited=true;

    var dl=$('users');
    (L.users||[]).forEach(function(u){
      var o=document.createElement('option');
      o.value=u.username;
      o.label=u.display_name||u.username;
      dl.appendChild(o);
    });

    var f=(L.users||[])[0];
    function av(){
      var n=$('user').value.trim();
      $('avatar').textContent=n?n[0].toUpperCase():'?';
      $('greeting').textContent=n?('Welcome, '+n):'Welcome back';
    }
    $('user').addEventListener('input',av);
    if(f){$('user').value=f.username;av();$('password').focus()}
    else{$('user').focus()}

    var sel=$('session'), def=L.default_session;
    (L.sessions||[]).forEach(function(s){
      var o=document.createElement('option');
      o.value=s.key;
      o.textContent=s.name;
      sel.appendChild(o);
    });
    var x=(L.sessions||[]).filter(function(s){return /xfce/i.test(s.key)})[0];
    sel.value=x?x.key:(def||(L.sessions&&L.sessions[0]&&L.sessions[0].key)||'');

    [['suspend','can_suspend','suspend'],['restart','can_restart','restart'],['shutdown','can_shutdown','shutdown']].forEach(function(p){
      if(L[p[1]]){$(p[0]).hidden=false;$(p[0]).onclick=function(){L[p[2]]()}}
    });

    L.show_prompt.connect(function(m,t){
      if(pending!==null){var p=pending;pending=null;L.respond(p)}
    });
    L.show_message.connect(function(m){msg(m)});
    L.authentication_complete.connect(function(){
      if(L.is_authenticated){
        msg('');
        L.start_session(sel.value||L.default_session);
      }else{
        pending=null;
        busy(false);
        msg('Incorrect username or password');
        $('password').value='';
        $('card').classList.remove('shake');
        void $('card').offsetWidth;
        $('card').classList.add('shake');
        L.cancel_authentication();
        $('password').focus();
      }
    });

    $('card').addEventListener('submit',function(e){
      e.preventDefault();
      var u=$('user').value.trim();
      if(!u)return;
      busy(true);
      msg('');
      pending=$('password').value;
      L.cancel_authentication();
      L.authenticate(u);
    });
  }

  addEventListener('GreeterReady',init);
  addEventListener('DOMContentLoaded',function(){setTimeout(init,300)});
})();
