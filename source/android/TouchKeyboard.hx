package android;

import openfl.Lib;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.events.TouchEvent;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.text.TextFormatAlign;

/**
 * On-screen keyboard for phones: swipe in from the right edge of the screen to open it,
 * swipe it back to the right (or tap X) to close it.
 * Every key sends a real key press, so typed secret codes (like "gose" in Freeplay) work.
 * It sits on top of the game and keeps its touches to itself while open.
 */
class TouchKeyboard extends Sprite
{
	static var instance:TouchKeyboard;

	static final ROWS:Array<Array<String>> = [
		['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
		['Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P'],
		['A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L'],
		['Z', 'X', 'C', 'V', 'B', 'N', 'M', 'DEL'],
		['CLOSE', 'SPACE', 'ENTER']
	];

	/** how close to the right edge a swipe has to start (fraction of the screen width) */
	static inline var EDGE:Float = 0.06;

	var panel:Sprite;
	var typed:TextField;
	var typedText:String = '';
	var open:Bool = false;
	var slide:Float = 1; // 0 = fully shown, 1 = hidden off the right edge
	var panelW:Float = 0;
	var keys:Array<{box:Sprite, label:String}> = [];

	// swipe tracking
	var swipeId:Int = -2;
	var swipeX:Float = 0;
	var swipeY:Float = 0;
	var swipeFromEdge:Bool = false;

	public static function init():Void
	{
		if (instance != null)
			return;
		instance = new TouchKeyboard();
		Lib.current.stage.addChild(instance);
	}

	function new()
	{
		super();
		visible = false;
		var stage = Lib.current.stage;
		stage.addEventListener(Event.RESIZE, function(_) build());
		stage.addEventListener(Event.ENTER_FRAME, onFrame);
		// swipe detection runs before anything else and never blocks the game
		for (capture in [true, false])
		{
			stage.addEventListener(TouchEvent.TOUCH_BEGIN, function(e:TouchEvent) swipeStart(e.touchPointID, e.stageX, e.stageY), capture, 200);
			stage.addEventListener(TouchEvent.TOUCH_END, function(e:TouchEvent) swipeEnd(e.touchPointID, e.stageX, e.stageY), capture, 200);
			stage.addEventListener(MouseEvent.MOUSE_DOWN, function(e:MouseEvent) swipeStart(-1, e.stageX, e.stageY), capture, 200);
			stage.addEventListener(MouseEvent.MOUSE_UP, function(e:MouseEvent) swipeEnd(-1, e.stageX, e.stageY), capture, 200);
		}
		build();
	}

	function swipeStart(id:Int, x:Float, y:Float)
	{
		if (id == swipeId && x == swipeX && y == swipeY)
			return;
		var w = Lib.current.stage.stageWidth;
		swipeId = id;
		swipeX = x;
		swipeY = y;
		// open: start at the right edge. close: start on the open keyboard
		swipeFromEdge = (!open && x > w * (1 - EDGE)) || (open && x > w - panelW);
	}

	function swipeEnd(id:Int, x:Float, y:Float)
	{
		if (id != swipeId || !swipeFromEdge)
			return;
		swipeFromEdge = false;
		var w = Lib.current.stage.stageWidth;
		var dx = x - swipeX;
		var dy = Math.abs(y - swipeY);
		if (!open && dx < -w * 0.08 && dy < w * 0.15)
			show(true);
		else if (open && dx > w * 0.12 && dy < w * 0.15)
			show(false);
	}

	function show(on:Bool)
	{
		open = on;
		if (on)
		{
			visible = true;
			typedText = '';
			typed.text = 'TYPE:';
		}
	}

	function onFrame(_)
	{
		var target = open ? 0.0 : 1.0;
		if (slide != target)
		{
			slide += (target - slide) * 0.35;
			if (Math.abs(slide - target) < 0.01)
				slide = target;
		}
		var w = Lib.current.stage.stageWidth;
		panel.x = w - panelW + panelW * slide;
		if (!open && slide >= 1)
			visible = false;
		// keep the keyboard above everything else on the stage
		var stage = Lib.current.stage;
		if (stage.getChildIndex(this) != stage.numChildren - 1)
			stage.setChildIndex(this, stage.numChildren - 1);
	}

	/** (Re)draws the keyboard for the current screen size. */
	function build()
	{
		removeChildren();
		keys = [];
		var stage = Lib.current.stage;
		var sw:Float = stage.stageWidth, sh:Float = stage.stageHeight;
		panelW = Math.min(sw * 0.62, sh * 1.6);
		var gap = panelW * 0.012;
		var keyW = (panelW - gap * 11) / 10;
		var keyH = Math.min(keyW * 0.95, sh * 0.13);
		var panelH = keyH * 5 + gap * 7 + keyH * 0.7;

		panel = new Sprite();
		panel.y = sh - panelH;
		var g = panel.graphics;
		g.beginFill(0x0B0718, 0.92);
		g.drawRoundRect(0, 0, panelW + 20, panelH, 18, 18);
		g.endFill();
		g.lineStyle(2, 0xFFFFFF, 0.15);
		g.drawRoundRect(0, 0, panelW + 20, panelH, 18, 18);
		addChild(panel);

		typed = new TextField();
		typed.defaultTextFormat = new TextFormat('_sans', Std.int(keyH * 0.38), 0xF5C542, true);
		typed.selectable = false;
		typed.mouseEnabled = false;
		typed.width = panelW - gap * 2;
		typed.height = keyH * 0.6;
		typed.x = gap;
		typed.y = gap;
		typed.text = 'TYPE:';
		panel.addChild(typed);

		var y = gap * 2 + keyH * 0.6;
		for (row in ROWS)
		{
			var widths = [for (k in row) keyWidth(k, keyW, gap)];
			var total = 0.0;
			for (wk in widths)
				total += wk;
			total += gap * (row.length - 1);
			var x = (panelW - total) / 2;
			for (i in 0...row.length)
			{
				addKey(row[i], x, y, widths[i], keyH);
				x += widths[i] + gap;
			}
			y += keyH + gap;
		}

		// the keyboard keeps its own touches: nothing reaches the game underneath
		for (type in [MouseEvent.MOUSE_DOWN, MouseEvent.MOUSE_UP, MouseEvent.CLICK, MouseEvent.MOUSE_MOVE])
			panel.addEventListener(type, function(e:MouseEvent) e.stopPropagation());
		for (type in [TouchEvent.TOUCH_BEGIN, TouchEvent.TOUCH_END, TouchEvent.TOUCH_MOVE])
			panel.addEventListener(type, function(e:TouchEvent) e.stopPropagation());

		panel.x = sw - panelW + panelW * slide;
	}

	function keyWidth(k:String, keyW:Float, gap:Float):Float
	{
		return switch (k)
		{
			case 'SPACE': keyW * 4 + gap * 3;
			case 'DEL' | 'ENTER' | 'CLOSE': keyW * 2 + gap;
			default: keyW;
		}
	}

	function addKey(label:String, x:Float, y:Float, w:Float, h:Float)
	{
		var box = new Sprite();
		box.x = x;
		box.y = y;
		drawKey(box, label, w, h, false);
		var t = new TextField();
		t.defaultTextFormat = new TextFormat('_sans', Std.int(h * (label.length > 1 ? 0.3 : 0.45)), 0xFFFFFF, true, null, null, null, null, TextFormatAlign.CENTER);
		t.selectable = false;
		t.mouseEnabled = false;
		t.width = w;
		t.height = h;
		t.text = label == 'CLOSE' ? 'X CLOSE' : label;
		t.y = (h - t.textHeight) / 2 - 2;
		box.addChild(t);
		box.buttonMode = true;
		box.addEventListener(MouseEvent.MOUSE_DOWN, function(e:MouseEvent)
		{
			e.stopPropagation();
			drawKey(box, label, w, h, true);
			press(label);
		});
		box.addEventListener(MouseEvent.MOUSE_UP, function(_) drawKey(box, label, w, h, false));
		box.addEventListener(MouseEvent.MOUSE_OUT, function(_) drawKey(box, label, w, h, false));
		panel.addChild(box);
		keys.push({box: box, label: label});
	}

	function drawKey(box:Sprite, label:String, w:Float, h:Float, down:Bool)
	{
		var g = box.graphics;
		g.clear();
		var color = switch (label)
		{
			case 'ENTER': 0x2E7D32;
			case 'DEL': 0x6A1B1B;
			case 'CLOSE': 0x3A2E58;
			default: 0x2A2A40;
		}
		g.beginFill(down ? 0xF5C542 : color, 1);
		g.drawRoundRect(0, 0, w, h, 10, 10);
		g.endFill();
	}

	function press(label:String)
	{
		switch (label)
		{
			case 'CLOSE':
				show(false);
				return;
			case 'DEL':
				TouchKeys.tapKey(8);
				typedText = typedText.substr(0, typedText.length - 1);
			case 'SPACE':
				TouchKeys.tapKey(32);
				typedText += ' ';
			case 'ENTER':
				TouchKeys.tapKey(13);
				typedText = '';
			default:
				TouchKeys.tapKey(label.charCodeAt(0)); // 'A'..'Z' = 65..90, '0'..'9' = 48..57
				typedText += label;
		}
		if (typedText.length > 24)
			typedText = typedText.substr(typedText.length - 24);
		typed.text = 'TYPE: ' + typedText;
	}
}
