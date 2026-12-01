"""Browsers: when the web host is busy (503) or a picture fails to download, try that file again
a few times instead of giving up (a failed file used to stop the game on the loading screen)."""
import glob, os, sys
hits = glob.glob(os.path.expanduser('~/haxelib/lime/*/src/lime/_internal/backend/html5/HTML5HTTPRequest.hx'))
if not hits:
    sys.exit('::error::Lime HTML5HTTPRequest.hx not found')
p = hits[0]
s = open(p, encoding='utf-8').read()
if '__tries' in s:
    print('already patched'); sys.exit()
def rep(a, b):
    global s
    assert a in s, a
    s = s.replace(a, b, 1)
rep('	private var request:XMLHttpRequest;', '''	private var request:XMLHttpRequest;
	private var __tries:Int = 0;
	private var __firstUri:String = null;''')
rep('''		request = new XMLHttpRequest();
''', '''		if (__firstUri == null) __firstUri = uri;
		request = new XMLHttpRequest();
''')
rep('		request.onreadystatechange = readyStateChange;', '''		request.onreadystatechange = function(event:Dynamic)
		{
			if (request != null && request.readyState == 4 && (request.status >= 500 || request.status == 429) && __tries < 6)
			{
				__tries++;
				request.onreadystatechange = null;
				var again = __firstUri;
				js.Browser.window.setTimeout(function() load(again, progress, readyStateChange), 500 * __tries);
				return;
			}
			readyStateChange(event);
		};''')
rep('''			image.addEventListener("error", function(event)
			{
''', '''			image.addEventListener("error", function(event)
			{
				var tries:Int = untyped image.__tries == null ? 0 : image.__tries;
				if (tries < 5 && !__isInMemoryURI(uri))
				{
					untyped image.__tries = tries + 1;
					js.Browser.window.setTimeout(function() image.src = uri + (uri.indexOf("?") > -1 ? "&" : "?") + "retry=" + (tries + 1), 600 * (tries + 1));
					return;
				}
''')
open(p, 'w', encoding='utf-8').write(s)
print('::notice::Lime patched: busy-server and failed-picture downloads are retried')
