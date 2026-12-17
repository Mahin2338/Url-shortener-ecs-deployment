const $ = selector => document.querySelector(selector);
const form = $('form');
const input = $('input');
const notice = $('#notice');

function read(key, fallback) {
  try { return JSON.parse(localStorage.getItem(key)) ?? fallback; }
  catch { return fallback; }
}
function save(key, value) {
  try { localStorage.setItem(key, JSON.stringify(value)); }
  catch { notice.textContent = 'Browser storage unavailable. Links will stay here until you refresh.'; }
}

function setTheme(dark) {
  document.documentElement.classList.toggle('dark', dark);
  $('#theme').setAttribute('aria-label', dark ? 'Use light mode' : 'Use dark mode');
  $('#theme svg').innerHTML = dark
    ? '<circle cx="12" cy="12" r="4"/><path d="M12 1v2m0 18v2M1 12h2m18 0h2M4 4l2 2m12 12 2 2M4 20l2-2M18 6l2-2"/>'
    : '<path d="M20 14A9 9 0 0 1 10 3a9 9 0 1 0 10 11Z"/>';
}
setTheme(read('dark', false));
$('#theme').onclick = () => {
  const dark = !document.documentElement.classList.contains('dark');
  setTheme(dark);
  save('dark', dark);
};

async function copy(link, label) {
  try {
    if (navigator.clipboard) await navigator.clipboard.writeText(link);
    else {
      const field = document.createElement('textarea');
      field.value = link;
      field.style.position = 'fixed';
      field.style.top = '0';
      document.body.append(field);
      field.select();
      try { if (!document.execCommand('copy')) throw Error(); }
      finally { field.remove(); }
    }
    label.textContent = 'Copied!';
    notice.textContent = 'Link copied.';
    setTimeout(() => { label.textContent = 'Copy'; }, 1800);
  } catch {
    window.prompt('Copy this link', link);
  }
}

let links = read('links', []);
function render() {
  $('#rows').replaceChildren();
  $('#empty').hidden = links.length > 0;
  $('#clear').hidden = !links.length;
  for (const {short, url} of links) {
    const row = $('#row').content.cloneNode(true);
    const a = row.querySelector('a');
    a.href = location.origin + '/' + short;
    a.title = a.href;
    a.querySelector('span').textContent = '/' + short;
    row.querySelector('p').textContent = url;
    const label = row.querySelector('button span');
    row.querySelector('button').onclick = () => copy(a.href, label);
    $('#rows').append(row);
  }
}
$('#clear').onclick = () => {
  links = [];
  notice.textContent = 'History cleared on this browser. Existing links still work.';
  save('links', links);
  render();
};
form.onsubmit = async event => {
  event.preventDefault();
  let url = input.value.trim();
  if (!/^[a-z][a-z0-9+.-]*:/i.test(url)) url = 'https://' + url;
  try {
    const parsed = new URL(url);
    if (!['http:', 'https:'].includes(parsed.protocol) || !parsed.hostname.includes('.') ||
        parsed.username || parsed.password || parsed.host === location.host) throw Error();
  } catch {
    notice.textContent = 'Enter a web address such as https://example.org.';
    input.focus();
    return;
  }
  $('.primary').disabled = true;
  notice.textContent = 'Shortening…';
  try {
    const response = await fetch('/shorten', {
      method: 'POST', headers: {'Content-Type':'application/json'}, body: JSON.stringify({url})
    });
    if (!response.ok) {
      notice.textContent = response.status === 400 ? 'Check the URL and try again.' : 'Could not shorten this link. Try again.';
      return;
    }
    const result = await response.json();
    links = [result, ...links.filter(item => item.short !== result.short)].slice(0, 10);
    input.value = '';
    notice.textContent = 'Link ready. Copy it below or open it to test.';
    save('links', links);
    render();
  } catch {
    notice.textContent = 'Could not reach Snip. Check your connection and try again.';
  } finally {
    $('.primary').disabled = false;
  }
};
render();
