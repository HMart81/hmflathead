/************************************ LICENSE *******************************************
# hmflathead GPL Source Code
# Copyright (C) 2025 Hilario Martins.
# 
# This file is part of the hmflathead GPL Source Code ("hmflathead Source Code")
# 
# hmflathead Source Code is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
# 
# hmflathead Source Code is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
# 
# You should have received a copy of the GNU General Public License
# along with hmflathead Source Code.  If not, see <http://www.gnu.org/licenses/>.
# 
# In addition, the hmflathead Source Code is also subject to certain additional terms. 
# You should have received a copy of these additional terms immediately following the terms and conditions of the GNU General Public License 
# which accompanied the hmflathead Source Code.  If not, please request a copy in writing from me at the address below.
# 
# If you have questions concerning this license or the applicable additional terms, you may contact in writing 
# Hilario Martins, Rua de Sanguinhedo 1010 4850-545 Vieira Do Minho Portugal.
# 
*********************************************************************************************************************************************/

module engine::gui;

/*
DOC(HM):

	Custom GUI System

	A simplistic retained mode gui system,
	I made it just to be able to create simple game menus with buttons.
	Still lacks a ton of functionality...

TODO:
    A ingame gui edit mode for easy placement of widgets,
    Perhaps even create a simple gui editor, using one of the 
	third party gui libraries, raygui or microui because this gui
	system is just to simplistic for tools.
*/

// region modules
import std::io;
import std::core::mem; // for malloc
import std::math;
import std::collections::list;
import engine::misc;
import engine::sys::ctype;
import engine::input;
//import engine::assets::astmng; // asset manager
import game::material::mat;
import game::material::manager::mtrmng;
import engine::logging::log;
import main;
import game;
import game::camview;
import game::actors::ent;
import engine::serialize::svs; // save system
import engine::sys::cvar;
import thirdparty::raylib5::rl;
import thirdparty::raygui5::rgui;
import thirdparty::raylib5::rlgl;
import engine::sys::render2d::r2d; // 2D rendering
import engine::sys::framework::soundbkd;
import engine::tools::editor;
// end_region

// region cvars
CVar ui_debugDraw   @public = { "ui_debugDraw",   CvFlag.BOOL | CvFlag.TOOL, "0", "show debug visualization for gui development, 0, 1, true, false" };
CVar ui_editGui     @public = { "ui_editGui",     CvFlag.BOOL | CvFlag.TOOL, "0", "turn on gui editing functionality for gui development, 0, 1, true, false" };
CVar ui_showAnchors @public = { "ui_showAnchors", CvFlag.BOOL | CvFlag.TOOL, "0", "toggles the view of the anchor points on each gui widget, requires ui_debugDraw to be on as well." };

fn void register_cvars() @public 
{
    cvar::@register(&ui_debugDraw);
    cvar::@register(&ui_editGui);
    cvar::@register(&ui_showAnchors);
}
// end_region

/* #region Anchors */
typedef GuiAnchor = inline Vec2f;

constdef GUIAnchorID : inline int
{
    TOP_LEFT = 0,
    TOP_CENTER,
    TOP_RIGHT,
    CENTER_LEFT,
    CENTER,
    CENTER_RIGHT,
    BOTTOM_LEFT,
    BOTTOM_CENTER,
    BOTTOM_RIGHT
}
const ANCHOR_COUNT = GUIAnchorID::values.len;

alias AnchorList = List{GuiAnchor};
alias AnchorArray = GuiAnchor[ANCHOR_COUNT];

<*
	init anchor points
	@param rect : "the rect to tell the anchors spreed distance"
	@require rect != rl::EMPTY_RECT
*>
fn AnchorArray initAnchors(RLRectangle rect)
{
    // init the anchors to attach stuff in guis
	Vec2f origin = rect.pos;
	AnchorArray anchors;
	anchors[GUIAnchorID.TOP_LEFT]      = (GuiAnchor)origin;
    anchors[GUIAnchorID.TOP_CENTER]    = (GuiAnchor)origin + {rect.w / 2, 0};
    anchors[GUIAnchorID.TOP_RIGHT]     = (GuiAnchor)origin + {rect.w, 0};
    anchors[GUIAnchorID.CENTER_LEFT]   = (GuiAnchor)origin + {0, rect.h / 2};
    anchors[GUIAnchorID.CENTER]        = (GuiAnchor)origin + {rect.w / 2, rect.h / 2};
    anchors[GUIAnchorID.CENTER_RIGHT]  = (GuiAnchor)origin + {rect.w, rect.h / 2};
    anchors[GUIAnchorID.BOTTOM_LEFT]   = (GuiAnchor)origin + {0, rect.h};
    anchors[GUIAnchorID.BOTTOM_CENTER] = (GuiAnchor)origin + {rect.w / 2, rect.h};
    anchors[GUIAnchorID.BOTTOM_RIGHT]  = (GuiAnchor)origin + {rect.w, rect.h};
	return anchors;
}

<*
	update anchor points when a widget object is resized or moved
	@param [&inout] anchors : "list of anchors to update the position for"
	@param pos : "a vec2 with origin position value"
	@param size : "a vec2 with new width and height values"
	@require anchors != null && anchors.len() > 0
*>
fn void updateAnchors(AnchorList* anchors, Vec2f pos, Vec2f size)
{
	(*anchors)[GUIAnchorID.TOP_LEFT]      = (GuiAnchor)pos;
    (*anchors)[GUIAnchorID.TOP_CENTER]    = (GuiAnchor)pos + {size.x / 2, 0};
    (*anchors)[GUIAnchorID.TOP_RIGHT]     = (GuiAnchor)pos + {size.x, 0};
    (*anchors)[GUIAnchorID.CENTER_LEFT]   = (GuiAnchor)pos + {0, size.y / 2};
    (*anchors)[GUIAnchorID.CENTER]        = (GuiAnchor)pos + {size.x / 2,size.y / 2};
    (*anchors)[GUIAnchorID.CENTER_RIGHT]  = (GuiAnchor)pos + {size.x, size.y / 2};
    (*anchors)[GUIAnchorID.BOTTOM_LEFT]   = (GuiAnchor)pos + {0, size.y};
    (*anchors)[GUIAnchorID.BOTTOM_CENTER] = (GuiAnchor)pos + {size.x / 2, size.y};
    (*anchors)[GUIAnchorID.BOTTOM_RIGHT]  = (GuiAnchor)pos + {size.x, size.y};
}

<*
	Display anchor points, mostly for debug purposes
	@param [&in] anchors : "list of anchors to draw"
	@require anchors != null && anchors.len() > 0
*>
fn void drawAnchors(AnchorList* anchors)
{
    if(!ui_showAnchors.getBool()) return;

	//r2d::drawSquare(origin ,8, rl::BLACK);
	RLColor color = rl::BLUE;
	int anchors_size = 5;
	r2d::drawSquare((*anchors)[GUIAnchorID.TOP_LEFT],     anchors_size, color);
    r2d::drawSquare((*anchors)[GUIAnchorID.TOP_CENTER],   anchors_size, color);
    r2d::drawSquare((*anchors)[GUIAnchorID.TOP_RIGHT],    anchors_size, color);
    r2d::drawSquare((*anchors)[GUIAnchorID.CENTER_LEFT],  anchors_size, color);
    r2d::drawSquare((*anchors)[GUIAnchorID.CENTER],       anchors_size, color); 
    r2d::drawSquare((*anchors)[GUIAnchorID.CENTER_RIGHT], anchors_size, color);
    r2d::drawSquare((*anchors)[GUIAnchorID.BOTTOM_LEFT],  anchors_size, color); 
    r2d::drawSquare((*anchors)[GUIAnchorID.BOTTOM_CENTER],anchors_size, color);
    r2d::drawSquare((*anchors)[GUIAnchorID.BOTTOM_RIGHT], anchors_size, color);
}

/* #endregion Anchors */

///////////////////////////////////////////////////////////////////////////
/*                                GUIRect

    NOTE(HM) simple data structure representing a square or image, 
    used for background images or single color rectangles.
*/
///////////////////////////////////////////////////////////////////////////
import game::lowlevel::bounds;

// #region constants
const int MIN_RECT_SIZE = 32;
// #endregion

macro scale(Type2 ojb, Vec2f dim) <Type2, Type3>
{
	switch
	{
		case Type2 == GUIRect:
		case Type2 == GUIWidget:
		case Type2 == WidgetContainer:
			if(Type3 == float)
			{
				ojb.scale(dim.x, dim.y);
			} 
			else if(Type3 == Vec2f)
			{
				ojb.scaleV(dim);
			}
		default: @todo();
	}
}

struct GUIRectFlags
{
    bool isHidden;
    bool isActive;
    // Todo(HM) 
	// Right now inFocus means mouse over, 
    // but in the future we could have a system where is a seperate thing, 
    // like you have a widget marked in focus but the mouse pointer is not ontop of it.
	bool inFocus; // GUIRect is the main one in focus
	bool isHot; // mouse is over the rect
    bool isCaptured; // used to know if the panel is capturing mouse input
    bool isDestroyed; // used to mark panels that are being destroyed
    bool showBounds; // used to debug the panel bounds
	bool selected;  // for the gui editor
}

struct GUIRect (SaveSystemInterface)
{
    inline RLRectangle rect; // x, y, width, height

    GUIRectFlags flags;
	// TODO(HM) use this bounds?
    //HMBounds bounds;
	AnchorList anchor;
	RLColor original_color; // to return to in case the bellow one is changed
    RLColor    color; // used if a simple colored rect
    HMaterial* mat;   // also encodes a color within it
}

fn void GUIRect.save(&self, SaveFile* file) @dynamic 
{
    svs::writeRect{RLRectangle}(file, misc::makeRect(self.pos, self.size));
	svs::write(file, (void*)&self.flags, GUIRectFlags::size);
	/*if(anchor.len)
	{
		foreach(p : anchor)
		{
			svs::writeVec2f(file, (Vec2f)p);
		}
	}*/
    svs::writeColor(file, self.original_color);
    svs::writeColor(file, self.color);
    // cannot save pointers so just save the material name
    svs::writeString(file, (self.mat != null) ? self.mat.name : "");
}

fn void GUIRect.reload(&self, SaveFile* file) @dynamic 
{
    RLRectangle rect;
    svs::readRect{RLRectangle}(file, &rect);
    self.pos = rect.pos;
    self.size = rect.size;
	svs::read(file, (void*)&self.flags, GUIRectFlags::size);
    svs::readColor(file, &self.original_color);
    svs::readColor(file, &self.color);
    String mat_name;
    svs::readString(file, &mat_name);
    if(mat_name != "") self.mat = mtrmng::getMaterial(mat_name);
}

fn void GUIRect.initRec(&self, RLRectangle rect, RLColor color)
{
    self.pos   = rect.pos;
    self.size  = rect.size;
    self.color = color;
	self.original_color = color;
	self.anchor.reserve(ANCHOR_COUNT);
	self.anchor.init_with_array(mem, initAnchors(self.rect)[..]);
}

fn void GUIRect.initV(&self, Vec2f pos, Vec2f size, RLColor color) @inline
{
    self.initRec({pos.x, pos.y, size.x, size.y}, color);
}

fn void GUIRect.init(&self) @inline
{
    self.initRec({0, 0, MIN_RECT_SIZE, MIN_RECT_SIZE}, rl::WHITE);
}

fn void GUIRect.deinit(&self) @inline 
{ 
    if(self.mat) self.mat = null;
    self.anchor.clear();
}

<*
	get a anchor point for GUIRect
	@param idx : "index of anchor to get"
	@require idx >= 0 && idx < ANCHOR_COUNT
*>
fn Vec2f GUIRect.getAnchor(&self, int idx)
{
	return self.anchor[idx];
}

<*
    Todo(HM) Make a way to select or view GUIRects with very low or huge sizes

    @param w_scaler : "value to scale the panel horizontally, from 0.05f to INF"
    @param h_scaler : "value to scale the panel verticaly, from 0.05f to INF"
    @require w_scaler >= 0.05f && h_scaler >= 0.05f
*>
fn void GUIRect.scale(&self, float w_scaler, float h_scaler) @inline 
{
    if( w_scaler >= 0.05f && w_scaler < 0.06f &&
        h_scaler >= 0.05f && h_scaler < 0.06f )
    {
        log::warning(FILE, "scaled a guirect to almost invisible size! Was that desired?");
    }

    self.width  *= w_scaler;
    self.height *= h_scaler;
	updateAnchors(&self.anchor, self.pos, self.size);
}

<*
    @param scale : "vector to scale the panel with, from 0.05f to INF"
    @require scale.x >= 0.05f && scale.y >= 0.05f
*>
fn void GUIRect.scaleV(&self, Vec2f scale) @inline => self.scale(scale.x, scale.y);

<*
    @param amount : "value to scale equaly both coordinates with, from 0.05f to INF"
    @require amount >= 0.05f
*>
fn void GUIRect.scale_equaly(&self, float amount) @inline => self.scale(amount, amount);

<*
    @param w_scaler : "value to scale x coordinate with"
    @param h_scaler : "value to scale y coordinate with"
    @require w_scaler >= 0.05f && w_scaler <= 1.0f
    @require h_scaler >= 0.05f && h_scaler <= 1.0f
*>
fn void GUIRect.scaleNormalized(&self, float w_scaler, float h_scaler) @inline 
{
    float x, y;
    x = math::clamp(w_scaler, 0.05f, 1.0f);
    y = math::clamp(h_scaler, 0.05f, 1.0f);
    /*
    if(w_scaler < 0.05f) { w_scaler = 0.05f; }
    else if(w_scaler > 1.0f) { w_scaler = 1.0f; }

    if(h_scaler < 0.05f) { h_scaler = 0.05f; }
    else if(h_scaler > 1.0f) { h_scaler = 1.0f; }
    */

    self.width  *= x;
    self.height *= y;
	updateAnchors(&self.anchor, self.pos, self.size);
}

<*
    Sets the size of the GUIRect, 
    units is in pixels.

	@param w : "size for x coordinate"
    @param h : "size for y coordinate"
*>
fn void GUIRect.setSize(&self, float w, float h) @inline 
{
    self.width  = w;
    self.height = h;
	updateAnchors(&self.anchor, self.pos, {w, h});
}

<*
    Sets the size of the GUIRect, vector units is in pixels.
*>
fn void GUIRect.setSizeV(&self, Vec2f scale) @inline => self.setSize(scale.x, scale.y);

<*
    gets the size of the GUIRect, units is in pixels.
*>
fn Vec2f GUIRect.getSize(&self) @inline => self.size;

<*
    gets the width of the GUIRect, units is in pixels.
*>
fn float GUIRect.getWidth(&self) @inline => self.width;

<*
    gets the height of the GUIRect, units is in pixels.
*>
fn float GUIRect.getHeight(&self) @inline => self.height;

<*
    replaces the position of the GUIRect, units is in pixels.
*>
fn void GUIRect.setPosition(&self, float x, float y) @inline {
    self.x = x;
    self.y = y;
	updateAnchors(&self.anchor, self.pos, self.size);
}

<*
    replaces position of the GUIRect, vector units is in pixels.
*>
fn void GUIRect.setPositionV(&self, Vec2f pos) @inline => self.setPosition(pos.x, pos.y);

<*
    adds to existing position of the GUIRect, units is in pixels.
*>
fn void GUIRect.addToPosition(&self, float x, float y) @inline {
    self.x += x;
    self.y += y;
	updateAnchors(&self.anchor, self.pos, self.size);
}

<*
    adds to existing position of the GUIRect, vector units is in pixels.
*>
fn void GUIRect.addToPositionV(&self, Vec2f pos) @inline => self.addToPosition(pos.x, pos.y);

<*
    gets current position of the GUIRect, vector units is in pixels.
*>
fn Vec2f GUIRect.getPosition(&self) @inline => self.pos;

fn void GUIRect.setMaterial(&self, String material_name) @inline 
{
    self.mat = mtrmng::getMaterial(material_name);
}

fn bool GUIRect.hasMaterial(&self) @inline => self.mat != null;

fn HMaterial* GUIRect.getMaterial(&self)
{
    if(self.hasMaterial()) {
        return self.mat;
    }
    return mtrmng::getMaterial("default");
}

fn RLTexture2D* GUIRect.getTexture(self)
{
    if(self.hasMaterial()) {
        return self.mat.getTexture(MTexture.DIFFUSE);
    }
    return &game::pContext.default_texture;
}

constdef GUIActionColor : inline int
{
	DEFAULT = 0,
	OVER,
	MDOWN,
	SELECTED,
	GRABED
}

const RLColor[*] GUIACTION_COLOR = {
	rl::WHITE,
	rl::RED,
	rl::BLUE,
	rl::YELLOW,
	rl::GREEN
};

<*
    @require color >= GUIActionColor.DEFAULT
*>
fn void GUIRect.setColor(&self, GUIActionColor color) 
{
    if(color >= (int)GUIACTION_COLOR.len)
    {
	    self.color = self.original_color;
        return;
    }
	self.color = GUIACTION_COLOR[color];
}

fn void GUIRect.fadeIn(&self, float factor) 
{
    /*if(self.hasMaterial())
    {
        self.mat.
    } else {*/
        //self.color = rl::colorLerp(self.color, rl::WHITE, factor);
        self.color.a = (char)misc::move_toward(self.color.a, 255.0f, factor);
    //}
}

fn void GUIRect.fadeOut(&self, float factor) 
{
    //self.color = rl::colorLerp(self.color, misc::INVISIBLE_COLOR, factor);
    //self.color.a = math::lerp(self.color.a, 0, factor);
    self.color.a = (char)misc::move_toward(self.color.a, 0, factor);
}

fn bool GUIRect.isValid(&self) @inline 
{
    if(self.width  >= MIN_RECT_SIZE && 
       self.height >= MIN_RECT_SIZE ) return true;
       
    return false;
}

fn void GUIRect.hide(&self) @inline 
{
    if(self.hidden()) return;
    self.flags.isHidden = true;
    self.deactivate();
}

fn void GUIRect.show(&self, bool activate = false) @inline
{
    if(!self.hidden()) return;
    self.flags.isHidden = false;
    if(activate) self.activate();
}

fn void GUIRect.debugBounds(&self, bool choice) @inline {
    self.flags.showBounds = choice;
}

fn bool GUIRect.displayBounds(&self) @inline {
    return self.flags.showBounds;
}

fn bool GUIRect.hidden(&self)  @inline => self.flags.isHidden;

fn void GUIRect.activate(&self) @inline {
    if(self.flags.isActive) return;
    self.flags.isActive = true;
}

fn void GUIRect.deactivate(&self) @inline {
    if(!self.flags.isActive) return;
    self.flags.isActive = false;
}

fn bool GUIRect.active(&self)  @inline => self.flags.isActive;

fn bool GUIRect.active_visible_infocus(&self) @inline 
{
	return (self.active() && !self.hidden() && self.asFocus());
}

fn bool GUIRect.active_visible_infocus_isMouseOver(&self) @inline 
{
	return (self.active() && !self.hidden() && self.can_be_interacted());
}

//    WARNING(HM)
//    If the 2D camera view is changed in any way besides moving in x and y
//    like if the camera is zoomed or the camera is rotated, this will break.
//    If so it will require conversion from world space coordinates to camera space.
fn bool GUIRect.isMouseOver(&self)
{
    if (!self.active() || self.hidden() || guieditor::as_focus() || game::pContext.showMessageBox)
	{
		return false;
	}

    // gets windows mouse position...
    Vec2f mouseWorldPos = game::get_system_cursor_pos();

    // scale the size of the cursor collision box to be small
    // enough to not trigger a mouse over while the
    // mouse pointer visualy, is still far away from the object.
    Vec2f mouse_size = game::getGameCursorSize() * 0.15f;
    RLRectangle mouseRect = misc::@recFromVecs(mouseWorldPos, mouse_size);

    if(rl::checkCollisionRecs(mouseRect, self.rect)) return true; 

	return false;
}

fn void GUIRect.setFocus(&self, bool choice)
{
	self.flags.inFocus = choice;
}

fn bool GUIRect.asFocus(&self)  @inline => self.flags.inFocus;
fn bool GUIRect.isHot(&self)  @inline => self.flags.isHot;

fn bool GUIRect.can_be_interacted(self)
{
	return (self.isHot() && self.asFocus());
}

fn bool GUIRect.cannot_be_interacted(self)
{
	return !self.can_be_interacted();
}

fn void GUIRect.update(&self) 
{
    if(self.hidden() || (guieditor::enabled() && guieditor::as_focus()) ||
 	   // if we enabled the microui test windows set focus to them 
	    game::pContext.show_microui_test_frames)
    {
       return; // do not update GUIRects when hidden or in editor mode
    }

    self.flags.isHot = self.isMouseOver();

	if(self.isHot())
	{
		(self.active()) ? self.setFocus(true) : self.setFocus(false);
	}
}

fn void GUIRect.draw(&self, bool selected = false)
{
    if(self.hidden()) return;

    if(self.hasMaterial())
    {
        // TODO(HM) find how to draw a image on a rounded rectangle!?

        RLTexture2D* texture = self.getTexture();
        Vec2f texture_size = { texture.width, texture.height };
        RLRectangle source = { 0, 0, texture_size.x, texture_size.y };
        RLRectangle* dist = &self.rect;

        RLColor diffuse_color = self.getMaterial().getStage(MStageType.DIFFUSE).color;
        if(selected) self.setColor(GUIActionColor.SELECTED);
		RLColor color = (selected) ? self.color : diffuse_color;

        RLBlendMode blending = (RLBlendMode)-1;
        Coverage coverage = self.getMaterial().coverage;
        switch //
        {
            case (bool)(coverage & Coverage.OPAQUE): 
                break; // do nothing here
            case (bool)(coverage & Coverage.PERFORATED) && (bool)(coverage & ~Coverage.TRANSLUCENT):
                blending = RLBlendMode.ALPHA;
            case (bool)(coverage & Coverage.TRANSLUCENT) && (bool)(coverage & ~Coverage.PERFORATED):
                blending = RLBlendMode.ALPHA_PREMUL;
                if(color.a == 255) // if the color is opaque
				{
					color.a = 128; // half transparent
					float r = misc::@mapValueRangeToOther(color.r, 0, 255, 0.0f, 1.0f);
					float g = misc::@mapValueRangeToOther(color.g, 0, 255, 0.0f, 1.0f);
					float b = misc::@mapValueRangeToOther(color.b, 0, 255, 0.0f, 1.0f);
					float a = misc::@mapValueRangeToOther(color.a, 0, 255, 0.0f, 1.0f);

					color.r = (char)math::floor((r * a) * 255);
					color.g = (char)math::floor((g * a) * 255);
					color.b = (char)math::floor((b * a) * 255);
				}
            case (bool)(coverage & Coverage.PERFORATED) && (bool)(coverage & Coverage.TRANSLUCENT):
                    blending = RLBlendMode.CUSTOM_SEPARATE; // use the custom blending mode
            /*case (bool)(self.mat.coverage & (Coverage.PERFORATED | Coverage.TRANSLUCENT)):
                blending = RLBlendMode.CUSTOM; // custom blending mode*/
            case (bool)(coverage & Coverage.BAD):
                log::error(FILE, "GUIRect with material %s has a bad material coverage type.", self.mat.name);
                unreachable();
        }

        bool with_blending;
        switch (blending)
        {
            case RLBlendMode.ALPHA:
            case RLBlendMode.ALPHA_PREMUL:
                with_blending = true;
                break;
            case RLBlendMode.CUSTOM:
                rl::setBlendFactors(rl::RL_ONE, rl::RL_ONE_MINUS_SRC_ALPHA, rl::RL_FUNC_ADD);
                rl::setBlendMode(RLBlendMode.CUSTOM);
                with_blending = true;
                break;
            case RLBlendMode.CUSTOM_SEPARATE:
                rl::setBlendFactorsSeparate(rl::RL_SRC_ALPHA, rl::RL_ONE_MINUS_SRC_ALPHA, rl::RL_ONE, rl::RL_ONE, rl::RL_FUNC_ADD, rl::RL_MAX);
                rl::setBlendMode(RLBlendMode.CUSTOM_SEPARATE);
                 with_blending = true;
                break;
            default: break; // opaque unless the image has invisible pixels...
                // NOTE(HM) center of the texture (rotation/scale point), 
                // it's relative to destination rectangle dimentions, not the screen dimentions.
                //rl::drawTexturePro(*texture, source, *dist, {0, 0}, 0.0f, color);
        }

        if(with_blending)
        {
            rl::@blendMode(blending)
            {
                // NOTE(HM) center of the texture (rotation/scale point), 
                // it's relative to destination rectangle dimentions, not the screen dimentions.
                rl::drawTexturePro(*texture, source, *dist, {0, 0}, 0.0f, color);
            };
        }
		else
		{
            rl::drawTexturePro(*texture, source, *dist, {0, 0}, 0.0f, color);
        }
    } 
    else
    {
		if(selected) self.setColor(GUIActionColor.SELECTED);
        r2d::@drawRect(self.rect, self.color);

		/*
		Vec2f v1,v2,v3,v4;
		float x, y, w, h;
		x = self.rect.x;
		y = self.rect.y;
		w = self.rect.w;
		h = self.rect.h;

		v1 = self.rect.pos;
		v2 = v1 + misc::VEC_DOWN * h;
		v3 = v2 + misc::VEC_RIGHT * w;
		v4 = v3 + misc::VEC_UP * h;
		rlgl::@quads()
		{
			rlgl::normal3f(0, 0, 1);
			rlgl::color(self.color);
			rlgl::vec2f(v1);
			rlgl::vec2f(v2);
			rlgl::vec2f(v3);
			rlgl::vec2f(v4);
		};
		*/
    }

    if(self.displayBounds())
	{
        r2d::drawRectangleLinesEx(self.rect, 1.0f, rl::RED);
    }
}

//////////////////// Name prefixes ///////////////////
const GUIWIDGET_NAME_PREFIX   = "GUIWidget_";
const GUILABEL_NAME_PREFIX    = "GUILabel_";
const GUIBUTTON_NAME_PREFIX   = "GUIButton_";
const GUICHECKBOX_NAME_PREFIX = "GUICheckBox_";
const GUIWIN_NAME_PREFIX      = "GUIWindow_";

//////////////// ******** WIDGET'S STRUCTS ******** ////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////
/////////////////////////////////////////////// Widgets ////////////////////////////////////////////////////

// NOTE(HM) GUIWidget is a general data structure representing anything inside a gui, like buttons and such.

const KIND_NONE      = 0;
const KIND_WIDGET    = 1;
const KIND_TEXT      = 2;
const KIND_BUTTON    = 3;
const KIND_CONTAINER = 4;
const KIND_CHECKBOX  = 5;

alias GUIWidgetCallback = fn void(any);
alias GUIWidgetList  = List{GUIWidget*};

interface WidgetInterface
{
    fn void init();
    fn void initExt() @optional;
    fn void deinit();
    fn void update();
    fn void draw();
    fn bool isWithinScreenBounds() @optional;
    fn bool isInWidget(int x, int y) @optional;
    fn void addTo(GUIWindow*);
    //fn void addToFrame(Frame*) @optional;
    fn GUIWindow* getParentWindow();
    fn void bindTo(GUIWidget* other);
    fn bool bound();
    fn void unbind();
    fn void link(GUIWidget* other);
    fn bool isLinked();
    fn void unlink();
    fn bool hasParentUIWindow() @optional;
    fn void setParentUIWindow(GUIWindow*) @optional;
    fn void releaseParentUIWindow() @optional;
    fn void connect(GUIWidgetCallback) @optional;
//
    /*fn bool onMouseOver(int x, int y) @optional;
    fn bool onMouseStopOver() @optional;
    fn bool onMouseButton(int x, int y, RLMouseButton button, bool pressed) @optional;
    fn bool onMouseWheel(int x, int y, int scroll) @optional;
	fn bool onKey(uint key, bool pressed) @optional;
	fn bool onJoystickAxis(int axis, float value) @optional;
	fn bool onJoystickButton(int button, bool pressed) @optional;
	fn void onSize(int w, int h) @optional;
	fn void onFocus(bool focus) @optional;*/
}

struct GUIWidget (WidgetInterface, SaveSystemInterface, Printable) 
{
    // extends GUIRect (super/base class)
    inline GUIRect super;

    int     id;  // used to uniquily identify each widget
    String  name;
    
    int kind;

    GUIWindow* parent_window;

    // For binding. One single binding for now, 
	// in the future we may have multiple bindings, 
	// if I come up with a good system for that...
    GUIWidget* other;

    // for linking
    GUIWidget* next; // for linked list of widgets

    // callbacks (function pointers...)
    GUIWidgetCallback onOver; // called when the mouse is over the widget
    GUIWidgetCallback onStopOver;
    GUIWidgetCallback onPress;
    GUIWidgetCallback onPressed;
    GUIWidgetCallback onSinglePress;
    GUIWidgetCallback onDoublePress;
    GUIWidgetCallback onRelease;
    GUIWidgetCallback onEnterKey; // called when the enter key is pressed while the widget is focused
    GUIWidgetCallback onLoad;   // called when the widget is loaded
}

fn void GUIWidget.save(&self, SaveFile* file) @dynamic 
{
    self.super.save(file);

    svs::writeInt(file, self.id);
    svs::writeString(file, self.name);
}

fn void GUIWidget.reload(&self, SaveFile* file) @dynamic 
{
    self.super.reload(file);

    int value;

    svs::readInt(file, &value);
	self.id = value;
	svs::readString(file, &self.name);
}

fn sz? GUIWidget.to_format(&self, Formatter* f) @dynamic 
{
    return f.printf(`GUIWidget { 
    "id" = %s,\n"name" = %s,\n"rect" = { x: %s, y: %s, width: %s, height: %s  },\n"color" = { r: %s, g: %s, b: %s, a: %s  },\n"material" = %s 
    }`, self.id, self.name, self.rect.x, self.rect.y, self.rect.width, self.rect.height, self.color.r, self.color.g, self.color.b, self.color.a, (self.mat != null) ? self.mat.name : "null");
}

fn void GUIWidget.init(&self) @dynamic 
{
    self.super.init();
    self.kind = KIND_WIDGET;
	self.name = GUIWIDGET_NAME_PREFIX;
}

fn void GUIWidget.deinit(&self) @dynamic
{
    self.unlink();
    self.unbind();
    if(self.hasParentUIWindow()) self.releaseParentUIWindow();
    self.super.deinit();
}

fn void GUIWidget.editor_interactions(&self)
{
    // when in gui edit mode, we can select widgets with the mouse
    // and they should all be set to not active, as that is part of
    // the gui logic and the editor doesn't care what widget is active
    // or not, no matter their state all will be selectable.
    if (self.asFocus())
    {
		if(self.isHot())
		{
			if (input::Action* action = input::getAction("editor_select")) {
				if(action.fnIsTriggered()) self.toggleSelection();
			}
		}
    }
}

fn void GUIWidget.update(&self) @dynamic 
{
    // NOTE(HM) if we are bound to another widget, 
	// we need to update our position no matter what,
    // even if hidden or interaction deactivated, 
    // this is so we are always kept relative to the parent position
    // each frame.
    if(self.bound())
    {
        Vec2f parent_origin = self.other.getPosition();
        // first calculate the walking distance from our current position 
		// to the current parent position
		Vec2f new_offset = self.getPosition() + parent_origin;
		// and after that remove from the previous calculation the parent
		// position so we keep the offset from it that we want. 
        new_offset -= parent_origin;
        //
        self.setPositionV(new_offset);
    }

    self.super.update(); // mouse over is done GUIRect update

    if((self.hidden() || game::pContext.show_microui_test_frames || 
       self.cannot_be_interacted()) && !guieditor::enabled())
	{ 
		return;
	}

    if(guieditor::enabled() && guieditor::as_focus())
    {
        // run editor keyboard interactions
        self.editor_interactions();
    }
}

// Function to calculate the color based on time
fn RLColor selected_color_anim(GUIWidget* wgt) @inline @local
{
    if(!wgt) return {0, 0, 0, 1};
    
    assert(wgt.parent_window != null);
    int time = wgt.parent_window.time;
    int flicker_milliseconds = 200;
    
    RLColor color;
    int r,g,b,a;
    //r = (int) (math::sin(time / 100) + 1) * 128 + 127;
    //g = (int) (math::cos(time / 50) + 1) * 128 + 127;
    //b = (int) (math::sin(time / 20) + 255) * 128 + 127;
    r = wgt.color.r;
    g = wgt.color.g;
    b = wgt.color.b;
    color.r = (char) r;
    color.g = (char) g;
    color.b = (char) b;
    //color.a = 0xFF;
    color.a = (char) (math::sin(time / flicker_milliseconds) + 1) * 128 + 127;
    
    return color;
}

<*
 @param [in] wgt : "widget to draw the origin coordinates for"
 @require wgt != null
*>
fn void GUIWidget.draw_origin_coordinates(GUIWidget* wgt) @inline 
{
    if(!wgt.isSelected()) return;
    
    int scr_w, scr_h;
    float lineThick  = 1.0f;
    scr_w = game::getScreenWidth();
    scr_h = game::getScreenHeight();
    
    Vec2f widget_center = wgt.getPosition();
    Vec2f widget_size   = wgt.getSize();
    
    // draw widget BBox and coordinates values
    Vec2f dbg_text_pos = widget_center;
    dbg_text_pos += misc::VEC_UP * (0.40f * widget_size.y);
    rl::drawText(
        string::tformat("(w:%dpx, h:%dpx) : (w:%d%%, h:%d%%)", widget_center.x, widget_center.y, 
        ((widget_center.x * 100) / scr_w), ((widget_center.y * 100) / scr_h)).zstr_tcopy(),
        (int)dbg_text_pos.x, (int)dbg_text_pos.y, 16, rl::RED
    );
    // draw widget center
    r2d::drawCircle((int)widget_center.x, (int)widget_center.y, 2.0f, rl::SKYBLUE);
    
    // draw lines going from widget center to the screen ends
    r2d::drawLineEx(widget_center,
        (widget_center + misc::VEC_LEFT * (scr_w - widget_center.x)),
        lineThick, rl::RED
    );
    r2d::drawLineEx(widget_center,
        (widget_center + misc::VEC_RIGHT * (scr_w - widget_center.x)),
        lineThick, rl::RED
    );
    r2d::drawLineEx(widget_center,
        (widget_center + misc::VEC_UP * (scr_h - widget_center.y)),
        lineThick, rl::RED
    );
    r2d::drawLineEx(widget_center,
        (widget_center + misc::VEC_DOWN * (scr_h - widget_center.y)),
        lineThick, rl::RED
    );
}

fn void GUIWidget.draw(&self) @dynamic 
{
    if(self.hidden()) return;
    
    if(self.isSelected())
    {
        //self.setSelectedColor(selected_color_anim(self));
        self.setColor(GUIActionColor.SELECTED);
        self.draw_origin_coordinates();
    }
    
    Vec2f center = self.getAnchor(GUIAnchorID.CENTER);

    switch (self.kind)
    {
        case KIND_TEXT:
            // draw text label
            GUIWidgetLabel* this = (GUIWidgetLabel*)self;
            ZString text = this.text.zstr_tcopy();
            if(text.len() > 0) 
            {
                switch (this.align)
                {
                case CENTER:
                    center.x -= (float)(this.text_len / 2);
                    center.y -= (float)this.font_size / 2;
                case LEFT:
                    center = self.getAnchor(GUIAnchorID.CENTER_LEFT);
					center.y -= this.font_size / 2.0f;
                case RIGHT:
                    center = self.getAnchor(GUIAnchorID.CENTER_RIGHT);
                    center.x -= this.text_len;
                }
                
                if(this.font != null)
				{
                    rl::drawTextEx(*this.font, text, {center.x, center.y}, (float)this.font_size, this.spacing, self.color);
                }
                else
				{
					rl::drawText(text, (int)center.x, (int)center.y, this.font_size, self.color);
				}
            }
            else
            {
                unreachable("cannot draw gui label '%s' because its size is zero!", self.name);
            }

            if(self.displayBounds())
            {
                r2d::drawRectangleLinesEx(self.rect, 1.0f, rl::RED);
            }
        case KIND_CONTAINER:
        case KIND_BUTTON:
            self.super.draw(self.isSelected());
        case KIND_CHECKBOX:
            // draw the checkbox
            GUIWidgetCheckBox* this = (GUIWidgetCheckBox*)self;
            center = this.getPosition(); //+ misc::VEC_LEFT * (this.getWidth() / 2.0f);
            //center += misc::VEC_DOWN * (this.getHeight() / 2.0f);
            int w, h;
            w = (int)this.rect.w;
            h = (int)this.rect.h;
            r2d::drawRectangle((int)center.x, (int)center.y, w, h, this.color);

            // draw the label
            if(this.label.len > 0)
            {
                Vec2f label_pos = center + misc::VEC_RIGHT * 25.0f;
                rl::drawText(this.label.zstr_tcopy(), (int)label_pos.x, (int)label_pos.y, 16, rl::BLACK);
            }
            
            if(this.isChecked())
            {
                r2d::drawRectangleLines((int)center.x, (int)center.y, w, h, rl::BLACK);
                r2d::drawLineEx(center, (center + misc::VEC_RIGHT * w), 2.0f, rl::GREEN);
                r2d::drawLineEx(center, (center + misc::VEC_DOWN * h), 2.0f, rl::GREEN);
            }
        default: break; // do nothing
    }
}

fn bool GUIWidget.isWithinScreenBounds(&self) @dynamic
{
    //if (self.hidden()) return false;

    RLRectangle screen_bounds = {
    .x      = 0,
    .y      = 0,
    .width  = game::getScreenWidth(),
    .height = game::getScreenHeight()
    };

    return rl::checkCollisionRecs(screen_bounds, self.rect) ? true : false;
}

fn bool GUIWidget.isWithinCoords(&self, int x, int y) @dynamic
{
    if (self.hidden()) return false;

    RLVector2 point = { (float)x, (float)y };
    return rl::checkCollisionPointRec(point, self.rect) ? true : false;
}

<*
 @param [in] window : "parent window"
 @require window != null
*>
fn void GUIWidget.addTo(&self, GUIWindow* window) @dynamic 
{
	window.addChildWidget(self);
    self.parent_window = window;

	/*if (self.parent_window.isInteractive) {
        self.activate();
    }*/
}

<*
 @ensure return != null
*>
fn GUIWindow* GUIWidget.getParentWindow(&self) @dynamic => self.parent_window;

<*
 @param [in] other : "other widget to bind to"
 @require other != null
*>
fn void GUIWidget.bindTo(&self, GUIWidget* other) @dynamic 
{
    if(self.bound()) {
        log::warning(FILE, "Cannot Bind %s to %s because is already bound to %s.", self.id, other.id, self.other.id);
        return;
    }
    // we are now bound to another widget
    self.other = other;
}

fn bool GUIWidget.bound(&self) @dynamic 
{
    return self.other != null;
}

fn void GUIWidget.unbind(&self) @dynamic 
{
    if(!self.bound()) {
        return;
    }
    self.other = null;
}

fn void GUIWidget.setSize(&self, float w, float h)
{
    if(w < MIN_RECT_SIZE || h < MIN_RECT_SIZE) {
		log::warning(FILE, "One or both size values of widget '%s::%d', were set to bellow the minimum.", self.name, self.id);
	}
    self.super.setSize(w, h);
}

fn void GUIWidget.link(&self, GUIWidget* target) @dynamic 
{
    if (target == null) return;

    if (self.isLinked()) {
        log::warning(FILE, "Cannot link %s to %s because is already linked to %s.", self.id, target.id, self.next.id);
        return;
    }
    self.next = target;
}

fn bool GUIWidget.isLinked(&self) @dynamic 
{
    return (self.next != null) ? true : false;
}

fn void GUIWidget.unlink(&self) @inline @dynamic 
{
    if (self.isLinked()) self.next = null;
}

fn bool GUIWidget.hasParentUIWindow(&self) @inline @dynamic
{
    return (self.parent_window != null) ? true : false;
}

fn void GUIWidget.setParentUIWindow(&self, GUIWindow* window) @inline @dynamic
{
    self.parent_window = window;
}

fn void GUIWidget.releaseParentUIWindow(&self) @inline @dynamic
{
    self.parent_window = null;
}

// editor functions
fn void GUIWidget.toggleSelection(&self) @inline => self.flags.selected = !self.flags.selected;
fn void GUIWidget.select(&self) @inline => self.flags.selected = true;
fn void GUIWidget.deselect(&self) @inline => self.flags.selected = false;
fn bool GUIWidget.isSelected(&self) @inline => self.flags.selected;

/////////////////////////////////////// extra widgets //////////////////////////////////////////////////////

const WIDGET_TEXT_SPACING = 2.0f; // @hardcode
const WIDGET_TEXT_DEFAULT_SIZE = 20; // @hardcode

enum TextAlign
{
    CENTER,
    LEFT,
    RIGHT,
}

struct GUIWidgetLabel 
{
    inline GUIWidget super;

    RLFont* font;
    int font_size;
    String text;
    TextAlign align;
    int text_len;
    float spacing; // spacing between characters, used for text rendering
}

fn void GUIWidgetLabel.init(&self) 
{
    self.super.init();
    self.kind = KIND_TEXT;
	self.name = GUILABEL_NAME_PREFIX; // Initial default name @hardcode
    self.original_color = rl::BLACK;
	// default uses the color set above
	self.setTextColor(rl::BLACK); //@hardcode
    self.spacing    = WIDGET_TEXT_SPACING;
    self.font_size  = WIDGET_TEXT_DEFAULT_SIZE; 
    self.align      = TextAlign.CENTER;
    //self.super.hide(); // don't draw our square shape
	self.deactivate(); // lables aren't clicable by default unlike buttons
}

fn void GUIWidgetLabel.deinit(&self) @inline 
{
    self.super.deinit();
    if(self.font) {
        // NOTE(HM) we don't deinit the font here, 
		// it is done by the main game singleton at game shutdown,
		// fonts can and are also shared between widgets, so it would cause issues removed.
        self.font = null;
    }
}

<*
	Updates the bounds of the text widget based on the current text and font.
	@require self.text != ""
*>
fn void GUIWidgetLabel.updateBounds(&self)
{
	// if using custom font, use it to measure text bounds
    if(self.font != null)
	{
        Vec2f bounds = rl::measureTextEx(*self.font, self.text.zstr_tcopy(), (float)self.font_size, self.spacing);
        self.text_len = (int)bounds.x; // saved to be used later if needed.
        self.setSize(bounds.x, bounds.y);
    } else { // use default font
        self.text_len = rl::measureText(self.text.zstr_tcopy(), self.font_size);
        self.setSize((float)self.text_len, (float)self.font_size);
    }
}

<*
    @ensure return != VEC2_ZERO
*>
fn Vec2f GUIWidgetLabel.getBounds(&self) @inline 
{
    // returns the bounds of the text, not the widget itself
    return { (float)self.text_len, (float)self.font_size };
}

<*
	@param [&in] font : "font to set"
*>
fn void GUIWidgetLabel.setFont(&self, RLFont* font) @inline 
{
    self.font = font;
    self.updateBounds();
}

<*
    @param [in] text : "the text being set"
    @require text.len > 0
*>
fn void GUIWidgetLabel.setText(&self, String text) @inline
{
    self.text = text;
    self.updateBounds();
}

<*
    @ensure return > 0
*>
fn float GUIWidgetLabel.textlen(&self) @inline 
{
    return self.text_len;
}

fn void GUIWidgetLabel.setTextColor(&self, RLColor color) @inline 
{
    self.color = color;
}

fn void GUIWidgetLabel.setAlign(&self, TextAlign align) @inline 
{
    self.align = align;
}

<*
    @param size : "how big is the text"
    @require size > 0
*>
fn void GUIWidgetLabel.setFontSize(&self, uint size) @inline 
{
    self.font_size = (int)size;
    self.updateBounds();
}

fn void GUIWidgetLabel.update(&self) 
{
    self.super.update();
}

fn void GUIWidgetLabel.draw(&self)
{
    self.super.draw();
}

<*
	Initializes a label widget with the given name and text.
	The label will use the given font and font size, if provided.
	The label will be deactivated by default, so it won't be interactive.
	The label will also be shown by default.

	@param [&inout] label : "label widget to initialize"
	@param [in] text : "text to display on the label"
	@param [in] font : "font to use for the label, can be null"
	@param font_size : "font size to use for the label, must be greater than 0 to be applied"
	@param text_color : "color of the text"
	@param [&inout] uiwin : "window to add the label to"
*>
fn void init_label(GUIWidgetLabel* label, String text, RLFont* font, int font_size, RLColor text_color, GUIWindow* uiwin) 
{
	label.init();
	int labels_count = uiwin.getChildWidgetCount(KIND_TEXT);
	label.id = labels_count + 1;
    // concatenate with window name
    if (label.id < 10)
	{
        label.name = string::tformat("%s_%s%d", uiwin.name, label.name.tconcat("0"), label.id);
        if (label.bound()) {
            label.name = string::tformat("%s_%s_%s%d", uiwin.name, label.other.name, label.name.tconcat("0"), label.id);
        }
    }
	else
	{
		label.name = string::tformat("%s_%s%d", uiwin.name, label.name, label.id);
		if (label.bound())
		{
			label.name = string::tformat("%s_%s_%s%d", uiwin.name, label.other.name, label.name, label.id);
		}
    }
	
	label.setText(text);
	label.setTextColor(text_color);
	if (font != null) {
		label.setFont(font);
	}
	if (font_size > 0) {
		label.setFontSize((uint)font_size);
	}
	label.show();
	label.addTo(uiwin);
}

////////////////////////////////////////////////////////////////////////////////////////////////////
//#################################### BUTTON ######################################################
////////////////////////////////////////////////////////////////////////////////////////////////////
// NOTE(HM) Button is a widget that can be pressed, 
// it has a default color and a sound that plays when pressed.

struct GUIWidgetButton
{
    // extends GUIWidget (super/base class)
    inline GUIWidget super;
    
    int press_count;
    bool pressed;
    bool reset;
    RLSound* interaction_sound;
}

fn void GUIWidgetButton.init(&self)
{
    self.super.init();
	self.kind = KIND_BUTTON;
    self.name = GUIBUTTON_NAME_PREFIX;
    self.setDefaultColor(rl::WHITE); //@hardcode
    self.setSound(&game::pContext.default_sound); //@hardcode, todo give this a better sound
	self.activate(); // make the button clicable
}

fn void GUIWidgetButton.deinit(&self) @inline 
{
    self.super.deinit();
    if (self.interaction_sound) self.interaction_sound = null;
}

fn void GUIWidgetButton.setDefaultColor(&self, RLColor color) @inline 
{
	self.original_color = color;
	// default uses the color set above
    self.setColor(GUIActionColor.DEFAULT);
}

<*
	Set the interaction sound for a button
	@param [&in] sound : "sound to point to"
*>
fn void GUIWidgetButton.setSound(&self, RLSound* sound) @inline 
{
    self.interaction_sound = sound;
}

/*
fn void GUIWidgetButton.onEnterKey(&self) @inline {
    if (self.isInteractive() == false || self.asFocus() == false) return;
    self.onSinglePress();
}
*/

fn void GUIWidgetButton.manage_interactions(&self)
{
    if (!self.active() || !self.asFocus()) return;
	
	any widget = any_make(self, GUIWidgetButton);

	if(self.isHot() == false)
	{
        if (self.onStopOver) self.onStopOver(widget);
		return;
    }

	@off() 
	{
		switch
		{
			case (rl::isKeyPressed(rl::KEY_RIGHT) && !rl::isKeyPressedRepeat(rl::KEY_RIGHT)):
			case (rl::isKeyPressed(rl::KEY_LEFT) && !rl::isKeyPressedRepeat(rl::KEY_LEFT)):    
			case (rl::isKeyPressed(rl::KEY_DOWN) && !rl::isKeyPressedRepeat(rl::KEY_DOWN)):    
			case (rl::isKeyPressed(rl::KEY_UP) && !rl::isKeyPressedRepeat(rl::KEY_UP)):
				log::info(CONSOLE, "Pressed: %s", input::getKeyboardKeyName((RLKeyboardKey)rl::getKeyPressed()));    
				if (self.selected) 
				{
					self.deselect();
					ChildrenWidgetQueue* others = &self.getParentWindow().childWidgets;
					if (others.len()) 
					{
						foreach(i, child: others) 
						{
							if(child.id == self.id + 1) {
								child.select();
								break;
							} else {
								if(i == others.len() - 1) { // wrap around
									others.@item_at(0).select();
									break;
								}
								continue;
							}
						}
					}
				}
		}
	};

    //game::log::info(Where.CONSOLE, "Gui: I'm over button: %s", self.name);
	bool btn_selected = self.isSelected();
	bool btn_not_selected = !btn_selected;

    if (btn_not_selected)
    {
		bool mouse_is_moving = self.getParentWindow().mouse_is_moving;

		// if mouse hovering function callback exists call it
        if(self.onOver) self.onOver(widget);

        // Todo(HM) support keyboard/gamepad navigation for buttons
        // like using tab or arrow keys to navigate between buttons and enter to press them
        if(ui_editGui.getBool())
        {
            // do other key presses when editing the gui
        }
        else
        {
            if (rl::isMouseButtonDown(RLMouseButton.LEFT) && self.press_count >= 1)
            {
                if (self.onPress) self.onPress(widget);
            }
            
            if (Action* action = input::getAction("mouse_double_press"))
            {
                if (action.fnDoubleTriggered(0.250f) && self.onDoublePress) { 
                    self.onDoublePress(widget);
                }
            }
            
            if (input::getAction("mouse_single_press").fnBecameTriggered())
            {
                if(self.onSinglePress) {
					self.onSinglePress(widget);
				}
            }

            if (rl::isMouseButtonReleased(RLMouseButton.LEFT))
            {
                if (self.onRelease) self.onRelease(widget); 
            }

            if (self.isHot() && rl::isKeyPressed(rl::KEY_ENTER) && !rl::isKeyPressedRepeat(rl::KEY_ENTER))
            {
                if (self.onEnterKey) self.onEnterKey(widget);
            }
        }
    }
	else if(btn_selected)
	{
		// todo something here when a botton is selected
	}
}

fn void GUIWidgetButton.update(&self)
{
    // NOTE(HM) still so much to learn about OOP...
    // I need to manully call the root widget update,
    // that is the update method from the super class GUIRect 
    // for the focus code to work
    self.super.update(); // for isMouseOver to run...
    //
    self.manage_interactions();
}

fn void GUIWidgetButton.draw(&self) 
{
    rl::@scissorMode((int)self.rect.x, (int)self.rect.y, (int)self.rect.width, (int)self.rect.height)
    {
        self.super.draw();
    };
}

<*
 @ensure return != null
*>
fn GUIWidgetButton* createButton() @inline 
{
    GUIWidgetButton* button = mem::new(GUIWidgetButton);
    button.init();
    return button;
}

////////////////////////////////////////////////// GUIWidget check box //////////////////////////////////////////////////////

alias CheckBoxListenerCallback = fn void(GUIWidgetCheckBox*);
struct GUIWidgetCheckBox 
{
    // extends GUIWidget (super/base class)
    inline GUIWidgetButton super;

    bool checked; // is the checkbox checked or not
    String label; // label for the checkbox

    CheckBoxListenerCallback onCheckBoxClicked;
}

fn void GUIWidgetCheckBox.init(&self) @inline 
{
    self.super.init();
	self.kind = KIND_CHECKBOX;
    self.name = GUICHECKBOX_NAME_PREFIX;
    self.color = rl::WHITE;
    self.onCheckBoxClicked = (CheckBoxListenerCallback)&GUIWidgetCheckBox.onMouseButton;
}

fn void GUIWidgetCheckBox.deinit(&self) @inline 
{
    self.super.deinit();
    if(self.label.len > 0) {
        self.label = "";
    }
}

fn void GUIWidgetCheckBox.update(&self) @inline 
{
    self.super.update();
}

fn void GUIWidgetCheckBox.draw(&self) @inline 
{
    self.super.draw();
}

fn bool GUIWidgetCheckBox.onMouseButton(&self, int x, int y, RLMouseButton button, bool pressed) @dynamic
{
	if (button == RLMouseButton.LEFT && pressed)
	{
		self.checked = !self.checked;
		if(self.onCheckBoxClicked) self.onCheckBoxClicked(self);
	    return true;
	}

    return false;
}

fn void GUIWidgetCheckBox.setChecked(&self, bool checked) @inline 
{
    self.checked = checked;
    self.color = (checked) ? rl::GREEN : rl::WHITE;
}

fn bool GUIWidgetCheckBox.isChecked(&self) @inline 
{
    return self.checked;
}

fn void GUIWidgetCheckBox.setLabel(&self, String label) @inline 
{
    self.label = label;
}

fn GUIWidgetCheckBox* createCheckBox(String label) @inline 
{
    GUIWidgetCheckBox* checkbox = mem::new(GUIWidgetCheckBox);
    checkbox.init();
    checkbox.setLabel(label);
    return checkbox;
}

//////////////////////////////////// GUIWINDOW //////////////////////////////////////

/*
    NOTE(HM) 
    
    A GUIWindow marked as window can be thought like a OS window, a place 
    where you put all icons, buttons and windows.
    Is where the entire GUI construct lives.
    
    BASIC GUI creation process:
    
    - Create a GUIWindow
        GUIWindow main_menu;
    - init the GUIWindow
    - if it should be the main window mark it as so
        main_menu.ini(... isDesktop: yes);
    - create any widgets
        GUIWidgetButton main_menu_button;
    - init the GUIWidget and add it to GUIWindow
        main_menu_button.init();
        main_menu_button.addTo(&main_menu);
*/

alias ChildrenWidgetQueue = GUIWidgetList; //List{GUIWidget*};
alias ChildrenUIWindowQueue = List{GUIWindow*};

struct GUIWindow (SaveSystemInterface) 
{
    // id
    String name;
    int number; // used to uniquily identify each window
    
    // visuals
    RLRectangle rect;
    RLColor color;
    // todo support more complex backgrounds
    RLTexture2D* tex;
    //
    
    // flags
    struct {
        bool isInteractive;
        bool isDesktop;
        bool visible;
        bool active;
	    bool selected; // for editor stuff
        bool loading; // when eventually we load guis from a file
        bool keyboardInput_enabled; // if true, the window will receive keyboard input, otherwise it will ignore it
        bool mouse_is_moving; // to detect mouse movement and implement hover effects
    }
    //
    // to handle timing while the window is open/active
    int time; // milliseconds

    // mouse position relative to the window
    Vec2f mouse_pos;
	List{GuiAnchor} anchor;

	HMSoundWorld* sound_world;
    
    // Lists
    //ChildrenWidgetQueue selected; // List of selected widgets, used for multi-selection in the editor, and also to keep track of what widgets are currently selected for other purposes like changing their color or properties.
    ChildrenWidgetQueue childWidgets;
    // todo make a queue for hidden childWidgets to better control what to hide and show.
    ChildrenUIWindowQueue childWindows;
    GUIWindow* desktop; // the home window, where we can return to
    GUIWindow* previous; // for window linkage, so we can go back to the previous window
    GUIWindow* next;     // for window linkage, so we can go to the next
}

fn void GUIWindow.save(&self, SaveFile* file) @dynamic {
// todo
}

fn void GUIWindow.reload(&self, SaveFile* file) @dynamic {
// todo
}

<*
    Initializes the window with the given name.
    if is marked as desktop, the window will cover the entire screen.
    else the window will be initialized with the given width and height.
    Then it will be registered with the local window manager.
    
    @param name : "name of the window"
    @param isDesktop : "if true, the window will cover the entire screen"
    @param w : "width of the window, used only if isDesktop is false"
    @param h : "height of the window, used only if isDesktop is false"
    @require rl::isWindowReady() == true
*>
fn void GUIWindow.init(&self, 
String name, 
bool isDesktop = false, 
int w = 800, 
int h = 600, 
bool shouldRegister = true
) {
    self.color = rl::WHITE;

    if(isDesktop)
    {
        self.isDesktop = true;
        if(self.desktop) self.desktop = null;
		w = game::getScreenWidth();
        h = game::getScreenHeight();
        assert(w > 0 && h > 0, 
			"GUIWindow.init: Cannot set window desktop to fullscreen because screen width or height is zero!!"
		);
    }

    self.number = (int)local_manager.windows.len() + 1;
    self.name = string::tformat("%s%s", GUIWIN_NAME_PREFIX, name);

    self.rect.w = w;
    self.rect.h = h;
	self.anchor.reserve(gui::ANCHOR_COUNT);
	self.anchor.init_with_array(mem, initAnchors(self.rect)[..]);
    
    //
	//NOTE(HM) by default the window is not active when created so set it as active.
    self.isInteractive = true; // by default the window is interactive
    self.show(); 			   // by default the window is visible
    
	if(shouldRegister)
    {
        GUIWindow* this = self;
        local_manager.register(this);
	}
}

// delete all down to the basic window
fn void GUIWindow.clear(&self) @inline
{
    if (self.childWidgets.len()) 
    {
        foreach(child: self.childWidgets) 
        {
            switch (child.kind) 
            {
                case gui::KIND_BUTTON:
                    ((GUIWidgetButton*)child).deinit(); 
                case gui::KIND_TEXT:
                    ((GUIWidgetLabel*)child).deinit(); 
                default:
                    child.deinit();
            }
        }
    }

	self.anchor.clear();

	if(self.sound_world) self.sound_world.shutdown();

	if(self.tex) self.tex = null;
	if(self.childWindows.len()) {
		foreach(it : self.childWindows) {
			it.deinit();
			it = null;
		}
		self.childWindows.clear();
	}
    if(self.desktop  != null) self.desktop  = null;
    if(self.previous != null) self.previous = null;
    if(self.next     != null) self.next     = null;
}


fn void GUIWindow.deinit(&this) @inline 
{
    this.clear();
    // last clear ourself
    local_manager.unregister(this);
}

fn void GUIWindow.setFocus(&self, bool focus) @inline 
{
    if (focus)
	{
        if(!self.active) self.activate();
		foreach(widget: self.childWidgets)
		{
			widget.setFocus(true);
		}
    } 
	else
	{
        if(self.active) self.deactivate();
		foreach(widget: self.childWidgets)
		{
			widget.setFocus(false);
		}
    }
}

fn void GUIWindow.setPosition(&self, float x, float y) @inline 
{
    self.rect.x = x;
    self.rect.y = y;
    self.stateChanged(game::pContext.time_ms, true);
}

fn void GUIWindow.setPositionV(&self, Vec2f pos) @inline 
{
    self.rect.x = pos.x;
    self.rect.y = pos.y;
    self.stateChanged(game::pContext.time_ms, true);
}

fn Vec2f GUIWindow.getPosition(&self) @inline 
{
    return {self.rect.x, self.rect.y};
}

fn void GUIWindow.setSize(&self, float w, float h) @inline 
{
    self.rect.width  = w;
    self.rect.height = h;
    self.stateChanged(game::pContext.time_ms, true);
}

fn Vec2f GUIWindow.getSize(&self) @inline 
{
    return {self.rect.width, self.rect.height};
}

fn void GUIWindow.activate(&self, bool activate = true, int _time = game::pContext.time_ms) @inline 
{
	self.time   = _time;
	self.active = activate;
}

fn void GUIWindow.deactivate(&self, int _time = game::pContext.time_ms) @inline 
{
    self.activate(false, _time);
}

// used when the window state changes like some widget is added/removed or modified in some ways.
fn void GUIWindow.stateChanged(&self, int _time, bool redraw ) 
{
	self.time = _time;
	if (redraw) {
		self.redraw(_time);
	}
	gui::updateAnchors(&self.anchor, self.rect.pos, self.rect.size);
	/*if ( state.GetBool( "noninteractive" ) ) {
		interactive = false;
	}
	else {
		if (window) {
			interactive = window->Interactive();
		} else {
			interactive = false;
		}
	}*/
}

fn String GUIWindow.getName(&self, bool fullname = false) @inline
{
	if(fullname) return self.name;
	return self.name.strip_start(GUIWIN_NAME_PREFIX);
}

fn void GUIWindow.setColor(&self, RLColor color) @inline 
{ 
	self.color = color;
	self.stateChanged(game::pContext.time_ms, true);
}

fn void GUIWindow.setBackgroundTexture(&self, String image_path) @inline 
{
	// TODO(HM) instead of loading textures one by one at material parsing
	// just load all textures before into RAM and create a data base
	// then just find the texture in the data base by pointing to it, 
	// perhaps using a special getter/manager similar to how materials are handled..
	//self.tex = texMang::findTexture(image_path);

	// or better, something like this,
	// load all images/textures on disk, but as RLImage's in normal RAM and create a data base
	// then just use the image to create a RLTexture on GPU VRAM, at usage time,
	// not 100% sure but this sounds more efficient...

	// Note, because of how materials are handled now, 
	// this texture may be loaded/exist in VRAM already by a previous material... :(
	// but in that case, I would need to go through all materials data base to try get it
	// imo is faster to just load it again, 
	// but I do need to rethink all this material system now... TODO
	self.tex = &&r2d::loadTexture(image_path);
}

fn bool GUIWindow.hidden(&self) @inline => !self.visible;

fn void GUIWindow.hide(&self) 
{
    if(self.hidden()) return;
    
    self.visible = false;

    // hide childWidgets
    
    if (self.childWidgets.len()) 
    {
        foreach(child: self.childWidgets) 
        {
           switch (child.kind) 
           {
                case gui::KIND_BUTTON:
                    ((GUIWidgetButton*)child).hide(); 
                case gui::KIND_TEXT:
                    ((GUIWidgetLabel*)child).hide(); 
                default:
                   ((GUIWidget*)child).hide(); 
            }
        }
    }

    if(self.sound_world) {
        self.sound_world.pause();
    }
}

fn void GUIWindow.show(&self) 
{
    if(!self.hidden()) return;
    
    self.visible = true;
    
    // todo find a way to only show certain children not all
    
    if (self.childWidgets.len()) {
        foreach(child: self.childWidgets) {
            switch (child.kind) {
                case gui::KIND_BUTTON:
                    ((GUIWidgetButton*)child).show(); 
                case gui::KIND_TEXT:
                    ((GUIWidgetLabel*)child).show(); 
                default:
                   ((GUIWidget*)child).show(); 
            }
        }
    }

    if(self.sound_world) {
		self.sound_world.activate();
		self.sound_world.playSound("Swallow", is_music: true);
    }
}

// TODO(HM) Each window should create and manage its own cursor
// and the game just routs the system mouse movements to the
// window cursor.
fn void GUIWindow.drawCursor(&self) @inline
{
    if(editor::isOpen(&game::pContext.editor)) return;
    
	if ( self.isInteractive && self.active && self.visible )
    {
		if(game::game_cursor_hidden()) game::show_game_cursor();
	}
    else
    {
		if(game::game_cursor_visible()) game::hide_game_cursor();
	}
}

fn void GUIWindow.update(&self, int _time) 
{
    if(self.hidden() && self.active == false) return;

    self.time = _time; // update gui time

    self.mouse_pos = rl::getMousePosition(); //- self.getPosition();
    self.mouse_is_moving = rl::getMouseDelta().length_sq() >= 1; // this will be zero if the mouse is not moving, and greater than zero if it is moving

    self.keyboardInput_enabled = !self.mouse_is_moving && rl::getCharPressed() != 0;

    if (self.childWidgets.len())
    {
        foreach(child: self.childWidgets)
        {
            switch (child.kind)
            {
                case gui::KIND_BUTTON:
                    if (self.keyboardInput_enabled) {
                        // do something here...
                        //if(!self.selected.contains(child)) {
                            //child.select();
                        //}
                    }

                    ((GUIWidgetButton*)child).update();
                case gui::KIND_TEXT:
                    ((GUIWidgetLabel*)child).update();
                case gui::KIND_CHECKBOX:
                    ((GUIWidgetCheckBox*)child).update();
                case gui::KIND_CONTAINER:
                    ((WidgetContainer*)child).update();
                default:
                    child.update(); 
            }
        }
    }

	if(self.sound_world)
	{
		foreach(music : self.sound_world.musics)
		{
			if(music.isPlaying())
			{
				if(game::pContext.pause_all_music || game::s_noaudio.getBool()) {
					music.pause();
				} else {
					music.update();
				}
			} 
			else if (!game::pContext.pause_all_music && !game::s_noaudio.getBool())
			{
				music.resume();
			}
		}
    }
}

fn void GUIWindow.redraw(&self, int _time)  
{
    if(self.hidden()) return;
    
    /*if ( r_skipGuiShaders.GetInteger() > 5 ) {
		return;
	}*/
    
	if (!self.loading)
	{
		self.time = _time;
	}
    
    // draw GUIWindow background
    if(self.tex)
	{
        assert(rl::isTextureValid(*self.tex));
        rl::drawTexture(*self.tex, (int)self.rect.x, (int)self.rect.y, self.color);
    }
	else
	{
        r2d::@drawRect(self.rect, self.color);
    }

    self.drawCursor();

    //r2d::drawCircleV(self.mouse_pos, 5, rl::RED); // debug mouse position
    
    // draw GUIWindow widgets childWidgets
    if (self.childWidgets.len())
    {
		// first draw the buttons
		foreach(child: self.childWidgets) 
        {
           if (child.kind == gui::KIND_BUTTON) ((GUIWidgetButton*)child).draw();
        }
		// now draw the labels
		foreach(child: self.childWidgets) 
        {
           if (child.kind == gui::KIND_TEXT) ((GUIWidgetLabel*)child).draw();
        }
		/*
        foreach(child: self.childWidgets) 
        {
           switch (child.kind) 
           {
                case gui::KIND_CONTAINER:
                    ((WidgetContainer*)child).draw();
                case gui::KIND_BUTTON:
                    ((GUIWidgetButton*)child).draw();
                case gui::KIND_TEXT:
                    ((GUIWidgetLabel*)child).draw();
                default:
                   child.draw();
            }
        }
		*/
    }

	// TODO(HM) drawing of child windows if they exist
	// Warning: right now this crashs the game
	/*if(self.childWindows.len()) {
		foreach(child: self.childWindows) 
        {
            child.draw(_time);
        }
    }*/
    
    self.debug();
}

/*
    Draws this window, but only if is the currently active GUI in the game,
    if not draws the other active window instead.
    This is a function that should be called from the main game loop.   
*/
fn void GUIWindow.draw(&this)
{
    GUIWindow* guiActive = game::pContext.guiActive;

    if ( guiActive == this )
	{
		guiActive.redraw(this.time);
	}
}

macro GUIWindow.getDesktop(&self)
{
    if(self.isDesktop) return self;

    return self.desktop;
    /*foreach(uiwin : local_manager.windows) {
        if(uiwin.isDesktop && uiwin.childWindows.len()) 
        { // see if this window is a child of the found desktop
            foreach(child : uiwin.childWindows) {
                if(child.name == self.name) {
                    return uiwin; // this is our parent desktop so return it
                }
            }
        }
    }*/
}

// set how many child windows are inside this other window (imagined as "pages")
fn void GUIWindow.setPageCount(&self, int count) => self.childWindows.reserve(count);

<*
    @param [&in] child : "child to register/add to the window"
    @param  idx : "index where to put the child, if -1 this is ignored"
*>
fn void GUIWindow.addChildWidget(&self, GUIWidget* child, int idx = -1 )
{
    if(idx >= 0) {
        self.childWidgets.insert_at(idx, child);
    } else {
        self.childWidgets.push(child);
    }
}

<*
    @param [&inout] child : "child to register/add to the window"
    @param  idx : "index where to put the child, if -1 this is ignored"
*>
fn GUIWindow* GUIWindow.addChildWindow(&self, GUIWindow* child, int idx = -1 )
{
    if(self.isDesktop) child.desktop = self;
    if(idx >= 0) {
        self.childWindows.insert_at(idx, child);
    } else {
        self.childWindows.push(child);
    }
    return child;
}

<*
    @param [&in] child : "child to register/add to the window"
    @param  idx : "index where to put the child, if -1 this is ignored"
    @require idx >= 0
*>
fn void GUIWindow.addPage(&self, int idx, GUIWindow* child)
{
    if(idx >= 0) {
        self.childWindows.insert_at(idx, child);
    } else {
        self.childWindows.push(child);
    }
}

<*
    @param idx : "index of the child widget to get"
    @ensure return != null
*>
fn GUIWidget* GUIWindow.getChildWidget(&self, int idx) @nodiscard
{
    return self.childWidgets.get(idx);
}

<*
    @param kind : "what kind of child widget to get the count for"
    @ensure return >= 0
*>
fn int GUIWindow.getChildWidgetCount(&self, int kind) @nodiscard
{
	int count;
    foreach(child : self.childWidgets)
	{
		if(child.kind == kind) count++;
	}
	return count;
}

<*
    @param idx : "index of the child window to get"
    @ensure return != null
*>
fn GUIWindow* GUIWindow.getChildWindow(&self, int idx) @nodiscard
{
    return self.childWindows.get(idx);
}

<*
	get a anchor point for GUIWindow
	@param idx : "index of anchor to get"
	@require idx >= 0 && idx < gui::ANCHOR_COUNT
*>
fn Vec2f GUIWindow.getAnchor(&self, int idx)
{
	return self.anchor[idx];
}

/////////////////////////////////////// DEBUG STUFF ///////////////////////
/////
macro GUIWindow.debugDrawBorder(&self)
{
	if(!ui_debugDraw.getBool()) return;

	if(self.isDesktop)
	{
		r2d::drawRectangleLinesEx(self.rect, 2.0f, rl::RED);
	}
	else
	{
		r2d::drawRectangleLinesEx(self.rect, 1.5f, rl::YELLOW);
	}
}

macro GUIWindow.debugDrawName(&self)
{
	if(!ui_debugDraw.getBool()) return;

	Vec2f pos = self.getAnchor(GUIAnchorID.TOP_LEFT);
	pos += misc::VEC_RIGHT * 50;
    pos += misc::VEC_DOWN * 50;
	ZString wind_name = string::tformat("GUI: \"%s\"", self.name).zstr_tcopy();
	if(self.isDesktop)
	{
        rl::drawText(wind_name, (int)pos.x, (int)pos.y, 9, rl::RED);
		RLFont* font = &game::pContext.font_default;
		Vec2f txt_size = rl::measureTextEx(*font, wind_name, game::MEDIUM_FONT_SIZE, 1.0f);
		if(self.childWindows.len())
		{
			foreach(child : self.childWindows)
			{
				rl::drawText(wind_name, (int)pos.x, (int)(pos.y + txt_size.x + 5), 9, rl::RED);
			}
		}
	}
	else
	{
        rl::drawText(wind_name, (int)pos.x, (int)pos.y, 9, rl::BLACK);
	}
}

macro GUIWindow.debugDrawWindTime(&self)
{
	if(!ui_debugDraw.getBool()) return;

	ZString time = string::tformat("GUI TIME: \"%s\"", self.time).zstr_tcopy();
	Vec2f pos = self.getAnchor(GUIAnchorID.TOP_LEFT);
	pos += misc::VEC_RIGHT * 50;
    pos += misc::VEC_DOWN * 100;
	if(self.isDesktop) {
    	rl::drawText(time, (int)pos.x, (int)pos.y, 9, rl::RED);
	} else{
    	rl::drawText(time, (int)pos.x, (int)pos.y, 9, rl::BLACK);
	}
}

macro GUIWindow.debugDrawCoords(&self)
{
	if(!ui_debugDraw.getBool()) return;

	float rect_x = self.rect.x;
	float rect_y = self.rect.y;
	float rect_w = self.rect.w;
	float rect_h = self.rect.h;
	Vec2f pos = self.getAnchor(GUIAnchorID.TOP_LEFT);
	pos += misc::VEC_RIGHT * 50;
    pos += misc::VEC_DOWN * 150;
	rl::drawText(
		string::tformat("(w:%dpx, h:%dpx) : (w:%d%%, h:%d%%)", rect_x, rect_y, 
		((rect_x * 100) / rect_w), ((rect_y * 100) / rect_h)).zstr_tcopy(),
		(int)pos.x, (int)pos.y, 9, rl::RED
	);
}

fn void GUIWindow.debug(&self, bool showHidden = true) 
{
	// show desktop window border in a diferent color
	self.debugDrawBorder();
	// show the Window name
	self.debugDrawName();
	// draw window time
	self.debugDrawWindTime();
	// window size
	self.debugDrawCoords();

	// draw the childWidgets BBox
	if (self.childWidgets.len())
	{
		foreach(child: self.childWidgets)
		{
			if(ui_debugDraw.getBool())
			{
				if(child.isSelected()) continue;

				Vec2f dbg_text_pos = child.getAnchor(GUIAnchorID.TOP_LEFT);
				dbg_text_pos = {child.rect.x, child.rect.y};
				dbg_text_pos += misc::VEC_UP * (0.30f * child.rect.height); 
				rl::drawText(
					string::tformat("[%s] = (w:%dpx, h:%dpx) : (w:%d%%, h:%d%%)", child.name, child.rect.x, child.rect.y, 
					((child.rect.x * 100) / self.rect.w), ((child.rect.y * 100) / self.rect.h)).zstr_tcopy(),
					(int)dbg_text_pos.x, (int)dbg_text_pos.y, 9, rl::RED
				);

				if(!gui::ui_showAnchors.getBool())
				{
					// draw widget center point
					r2d::drawCircle((int)child.rect.x, (int)child.rect.y, 2.0f, rl::SKYBLUE);
					r2d::drawRectangleLinesEx(child.rect, 1.5f, rl::RED);
				}

				// draw in the corner of the window the name of the current hot child
				if(child.can_be_interacted())
				{
					Vec2f top_corner = self.getAnchor(GUIAnchorID.TOP_LEFT);
					rl::drawText(
						string::tformat("Hot Widget = %s", child.name).zstr_tcopy(),
						(int)top_corner.x + 50, (int)top_corner.y + 50, 32, rl::SKYBLUE
					);
				}

				/*if(child.asFocus())
				{
					r2d::drawRectangleLinesEx(child.rect, 2.0f, rl::PINK);
				}*/
			}
			if(ui_showAnchors.getBool())
			{
				r2d::drawRectangleLinesEx(child.rect, 1.5f, rl::RED);
			}
			gui::drawAnchors(&child.anchor);
		}
	}

	// also debug any child Windows (will show even hidden windows)
	if (self.childWindows.len()) 
	{
		foreach(child: self.childWindows)
		{
			child.debug();
			/*if(child.selected) continue;
			child.debugDrawBorder();
			self.debugDrawName();
			self.debugDrawWindTime();
			gui::drawAnchors(&child.anchor);*/
		}
	}
}

//#region window_manager
////////////////////////////////// WINDOW MANAGER //////////////////////////////////////

constdef GUIMode : inline int
{
    NORMAL = 1,
    EDITOR
}

alias UIWindowList = List{GUIWindow*};

// NOTE(HM) TODO(HM) Rename to MenuOS?
// Every user GUI should have at lest one GUIWindow,
// a data structure to put everything that makes up a user GUI inside.
struct GUIWindowManager 
{
    UIWindowList windows;
    GUIMode mode;
}

GUIWindowManager local_manager @local;
GUIWindowManager* gpWindowManager = &local_manager;

<*
 @param [&in] _uiwin : "the window to register"
*>
fn void GUIWindowManager.register(&self, GUIWindow* _uiwin) @inline
{
    if(self.hasWindow(_uiwin))
    {
        log::warning(FILE, "Cannot register \"%s\" because is already registered.", _uiwin.name);
        return;
    }
    self.windows.push(_uiwin);
}

<*
 @param [&inout] _uiwin : "the window to remove"
*>
fn void GUIWindowManager.unregister(&self, GUIWindow* _uiwin) @inline 
{
    foreach(uiwin : self.windows) {
        if(uiwin.name == _uiwin.name) {
            self.windows.remove_item(uiwin);
            uiwin = null;
            return;
        }
    }
}

<*
 @param [&in] _uiwin : "the window to look for"
*>
fn bool GUIWindowManager.hasWindow(&self, GUIWindow* _uiwin)
{
    foreach(uiwin : self.windows)
    {
        //if(uiwin.name == _uiwin.name)
        if(uiwin == _uiwin) // compare window pointers instead is faster
        {
            return true;
        }
    }
    return false;
}

<*
 @param [in] name : "name of window to fetch/get"
*>
fn GUIWindow* GUIWindowManager.get(&self, String name)
{
    foreach(guiwin : self.windows)
	{
		String win_name = guiwin.name.strip_start(GUIWIN_NAME_PREFIX);
        if(win_name == name) {
            return guiwin;
        }
    }
    return null;
}

fn void GUIWindowManager.update(&self, int _time) 
{
    /*if(ui_editGui.getBool()) {
        // enable edit mode
        if(self.mode != EDITOR) self.editor(true);
    } else {
        // disable edit mode
       if(self.mode == EDITOR) self.editor(false);
    }*/
    self.enable_editor_mode(gui::ui_editGui.getBool());

    if(self.windows.len()) 
    {
        foreach(uiwin: self.windows) 
        {
            if(uiwin.active) 
            {
                uiwin.update(_time);
                if(self.mode == EDITOR && !editor::isFocused(&game::pContext.editor)) {
                    // put something here if in gui editor mode but not 
                    // focused on the editor...
                }

                if(self.mode == EDITOR)
                {
                    guieditor::update(uiwin);
                }
            }
        }
    }
}

fn void GUIWindowManager.draw(&self, int screenWidth, int screenHeight) @inline 
{
    if(self.windows.len()) 
    {
        foreach(uiwin: self.windows) 
        {
            uiwin.draw();
            
            if(self.mode == EDITOR && !editor::isOpen(&game::pContext.editor))
            {
                //drawGuiEditor(uiwin); TODO(HM) draw this through the new editor
            }

            if(self.mode == EDITOR)
            {
                // draw the gui editor
                guieditor::draw(uiwin);
            }
        }
    }
}

fn void GUIWindowManager.free(&self) 
{
    if(self.windows.len()) foreach(uiwin: self.windows) uiwin.deinit();
    self.windows.free();
}

fn void GUIWindowManager.enable_editor_mode(&self, bool choice = false) 
{
    self.mode = (choice) ? EDITOR : NORMAL;
}

//#endregion window_manager

//////////////////////////////////// CONTAINER //////////////////////////////////////
module engine::gui::container::cont; //@UNFINISHED !!!

import thirdparty::raylib5::rl;
import engine::gui;
import engine::misc;
import engine::sys::ctype;
import std::collections::list;
import game;

alias ContainerQueue = List{any};

const uint TOP_TO_BOTTOM = 1;
const uint BOTTOM_TO_TOP = 2;
const uint LEFT_TO_RIGHT = 3;
const uint RIGHT_TO_LEFT = 4;

struct ContainerParams @packed
{
    uint direction;
    RLColor background_color;
    struct pad 
	{
		int top;
		int left;
		int right;
		int bottom;
	}
    uint itemGap;
    struct minSize
    {
        uint w;
        uint h;
    }
    struct border_between
    {
        uint lineThick;
        RLColor color;
    }
}

struct WidgetContainer 
{
    inline GUIWidget super;

    ContainerParams params;
    ContainerQueue children;
}

macro WidgetContainer.@container(&self, GUIWindow* uiwin, ContainerParams params; @body(self)) 
{
    self.init(params);
    uiwin.addChild(self);
    @body(self);
}

fn void WidgetContainer.init_default_params(&self) 
{
	self.params = {
		.direction = TOP_TO_BOTTOM,
		.background_color = rl::GRAY,
		.itemGap = 5,
		.pad = {
			.top = 10,
			.left = 5,
			.right = 5,
			.bottom = 9
		},
		.minSize = {
			.w = 200,
			.h = 200
		},
		.border_between = {
			.lineThick = 3,
			.color = rl::BLACK
		}
	};
}

fn void WidgetContainer.init(&self, ContainerParams* _params = null) @inline 
{
    self.super.init();
    self.kind = gui::KIND_CONTAINER;
    if(_params) {
		self.params = *_params;
	} else {
		self.init_default_params();
	}
    self.color = self.params.background_color;
	self.setSize(self.params.minSize.w, self.params.minSize.h);
}

fn void WidgetContainer.deinit(&self) @inline 
{
    self.super.deinit();
}

fn void WidgetContainer.update(&self) 
{
    self.super.update();

    float pad_left, pad_right, pad_top, pad_bottom;
    pad_top    = self.params.pad.top;
    pad_left   = self.params.pad.left;
    pad_right  = self.params.pad.right;
    pad_bottom = self.params.pad.bottom;
    
    GUIWidget* previous;
    Vec2f offset;
    Vec2f anchor = self.getPosition() + misc::VEC_LEFT * pad_left;
    anchor += misc::VEC_DOWN * pad_top;

    foreach(i, child : self.children)
    {
        GUIWidget* wdg = anycast(child, GUIWidget)!!;
        defer previous = wdg;

        // todo
        switch(self.params.direction)
        {
            case TOP_TO_BOTTOM:
                if(i == 0) {
                    offset = anchor;
                    wdg.setPositionV(offset);
                } else {
                    offset += misc::VEC_DOWN * ( previous.getHeight() + self.params.itemGap);
                    wdg.setPositionV(offset);
                }

                if(i != 0, self.children.len() >= 2 && self.params.border_between.lineThick != 0)
                {
                    Vec2f start, end;
                    start = offset + misc::VEC_UP * ((float)self.params.itemGap / 2.0f);
                    end   = start + misc::VEC_LEFT * (self.getWidth() - pad_right);
                    rl::drawLineEx( start, end, 
                        self.params.border_between.lineThick, self.params.border_between.color
                    );
                }
            case BOTTOM_TO_TOP: @todo();
            case LEFT_TO_RIGHT: @todo();
            case RIGHT_TO_LEFT: @todo();
            default:
                unreachable("invalid WidgetContainer direction");
        }

        switch (child.type)
        {
            case GUIWidgetButton:
                anycast(child, GUIWidgetButton)!!.update();
            case GUIWidgetLabel:
                anycast(child, GUIWidgetLabel)!!.update();
            case WidgetContainer: // container inside another
                anycast(child, WidgetContainer)!!.update();
            default:
                unreachable("unkown gui widget typeid");
        }
    }
}

fn void WidgetContainer.draw(&self) 
{
    self.super.draw();

    foreach(child : self.children) {
        switch (child.type)
        {
            case GUIWidgetButton:
                anycast(child, GUIWidgetButton)!!.draw();
            case GUIWidgetLabel:
                anycast(child, GUIWidgetLabel)!!.draw();
            case WidgetContainer: // container inside another
                anycast(child, WidgetContainer)!!.draw();
            default:
                unreachable("unkown gui widget typeid");
        }
    }
}

fn void WidgetContainer.register(&self, any child) @inline 
{
    self.children.push(child);
    @catch(anycast(child, GUIWidget).bindTo((GUIWidget*)self));
}

/////////// end of module WidgetContainer

module engine::gui::immediate::imui;

import std::io;
import thirdparty::raylib5::rl;
import engine::logging::log;
import engine::sys::render2d::r2d;
import engine::assets_api::astmng; // asset manager
import main;
import game;
import std::math;
import engine::misc;
import engine::sys::ctype;

alias asstManager @local = astmng::pAssetsLib;

enum IMUI_FONTs : int (String name) @local
{
    BIG    {"candara.fnt"},
    MEDIUM {"candara.fnt"},
    SMALL  {"candara.fnt"}
}

enum IMUI_KINDs : int (String str)
{
    FRAME  {"Frame"},
	BUTTON {"Button"},
	LABEL  {"Label"}
}

struct IMUI_Style
{
    IMUI_KINDs kind;
    IMUI_FONTs  font;
    RLRectangle rect; // position and size of the "widget"
	float frame_height_scaler; // value 0.0f to 1.0f
    RLColor default_color;
    RLColor hot_color;
    RLColor active_color;
}

const IMUI_Style[*] IMUI_STYLES = {
    {
        .kind = FRAME,
        .font = IMUI_FONTs.SMALL,
        .rect = {0, 0, 100, 50},
		.frame_height_scaler = 1.0f,
        .default_color = rl::DARKGRAY
    },
    {
        .kind = BUTTON,
        .font = IMUI_FONTs.SMALL,
        .rect = {0, 0, 100, 50},
        .default_color = rl::YELLOW,
        .hot_color = rl::RED,
        .active_color = rl::GREEN
    },
    {
        .kind = LABEL,
        .font = IMUI_FONTs.MEDIUM,
        .rect = {0, 0, 100, 50},
        .default_color = rl::BLACK,
        .hot_color = rl::YELLOW,
        .active_color = rl::RED
    }
};


fn IMUI_Style* getStyle(IMUI_KINDs kind) @inline @nodiscard
{
	foreach(&style : IMUI_STYLES){
		if(style.kind == kind) return style;
	}
	return null;
}


//const NEXT_MOUSE_QUERY_DELAY = 150; //ms
struct IMUI_Context
{
    //int next_mouse_query_time;
    Vec2f mouse_pos;
    int time;  // gui time
}

<*
	Update mouse position for gui interactions
	@param [&inout] ctx : "pointer to the gui context"
	@param mp : "the mouse position vector values"
*>
fn void update_mouse_pos(IMUI_Context* ctx, Vec2f mp) @inline
{
	ctx.mouse_pos = mp;
}

<*
	Update mouse position for gui interactions
	@param [&inout] ctx : "pointer to the gui context"
	@param _time : "the current game time in milliseconds"
*>
fn void update_time(IMUI_Context* ctx, int _time) @inline
{
	ctx.time = _time;
}

const FRAME_HEIGHT_PERCENTAGE @local = 0.10f;
fn bool beginFrame(IMUI_Context* ctx, RLRectangle* rect = null, RLColor color = {}, String title = "") @nodiscard
{
    IMUI_Style* style;
    bool style_set;

    if(rect == null && color == rl::BLANK) {
        style = getStyle(FRAME); //IMUI_STYLES[IMUI_KINDs.FRAME.ordinal];
		rect  = &style.rect;
        color = style.default_color;
        style_set = true;
    }

    assert(misc::isValidRect(*rect));

    if(title) {
        int title_bar_height;
        // remove the height of the bar from the main frame rect height
		title_bar_height = (int)(FRAME_HEIGHT_PERCENTAGE*rect.height); // set main overall bar height (after set, do not change)
        rect.height -= title_bar_height;
        // now move the frame rect down amount being height of the frame
		// do not change title_bar_height, use frame_height_scaler to scale the bar height if needed.
        if(!style_set) { rect.y += title_bar_height; } else { rect.y += style.frame_height_scaler * title_bar_height; }
        r2d::drawRectangleRec(*rect, color);

        // draw a title bar rectangle
		float bar_rect_x = rect.x;
        float bar_rect_y = rect.y - title_bar_height;
		RLRectangle bar_rect = {bar_rect_x, bar_rect_y, rect.width, title_bar_height};
        r2d::drawRectangleRec(bar_rect, rl::DARKGRAY);
        // draw the title text
        int font_size; 
        if(style_set) { 
            font_size = asstManager.getFont(style.font.name).baseSize;
        } else {
            font_size = rl::getFontDefault().baseSize;
        }
        font_size        = (int)(font_size * 1.0f);
        int title_size   = rl::measureText(title.zstr_tcopy(), font_size);
        int title_offset = (int)math::round(0.015f * rect.width);
        rl::drawText( 
            text: title.zstr_tcopy(),
            posX: (int)(rect.x + title_offset),
            posY: (int)((bar_rect_y + (title_bar_height / 2.0f)) - (font_size / 2.0f)),
            fontSize: font_size,
            color: rl::BLACK
        );

        // draw a close "button"
        ZString close_text = string::tformat_zstr("%c", '0x001F');
        font_size = (int)(font_size * 1.0f);
        int symb_size = rl::measureText(close_text, font_size);
        RLRectangle btn_rect = {
            .x = ((rect.x + rect.width) - 3 * ((float)symb_size / 2)),
            .y = ((bar_rect_y + (title_bar_height / 2.0f)) - (font_size / 2.0f)),
            .width = symb_size,
            .height = 2 * (float)font_size / 2
        };
        //r2d::drawRectangleRec(btn_rect, rl::RED);
        
        RLColor btn_color = rl::BLACK;

        Vec2f mouse_size = game::getGameCursorSize() * 0.5f; // half size of the cursor
        RLRectangle mouseRect = misc::@recFromVecs(ctx.mouse_pos, mouse_size);
        if (rl::checkCollisionRecs(mouseRect, btn_rect)) {
            btn_color = {0x1E, 0x1E, 0x1E, 0xFF};
            if(rl::isMouseButtonPressed(RLMouseButton.LEFT)) {
                if(rl::checkCollisionPointRec(ctx.mouse_pos, btn_rect)) {
                    io::printfn("I pressed close FRAME '%s'", title);
                    return false;
                }
            }
        };

        rl::drawText( 
            text: close_text,
            posX: (int)btn_rect.x,
            posY: (int)btn_rect.y,
            fontSize: font_size,
            color: btn_color
        );

		// frame drag
		/*if (rl::checkCollisionRecs(mouseRect, bar_rect)) {
            if(rl::isMouseButtonDown(RLMouseButton.LEFT)) {
				io::printfn("drag FRAME '%s'", title);
                rect.x += ctx.mouse_pos.x;
        		rect.y += ctx.mouse_pos.y;
            }
        };*/
    } else {
        // just draw a simple rectangle
        r2d::drawRectangleRec(*rect, color);
    }

    return true;
}

macro endFrame(IMUI_Context* ctx) {
}

macro bool @makeFrame(ctx, rect, color = rl::CTRANSPARENT, title = ""; @body()) {
    bool result;
    if((result = beginFrame(ctx, rect, color, title))) {
        @body();
    }
    endFrame(ctx);
    return result;
}

fn bool doButton(IMUI_Context* ctx, String name, String label, Vec2f pos) 
{
    bool result;
	IMUI_Style* style = getStyle(BUTTON);

    RLRectangle rect = style.rect;
    rect.pos = pos;
    r2d::drawRectangleRec(rect, style.default_color);

    //if(ctx.time >= ctx.next_mouse_query_time) {
        Vec2f mouse_size = game::getGameCursorSize() * 0.5f; // half size of the cursor
        RLRectangle mouseRect = misc::@recFromVecs(ctx.mouse_pos, mouse_size);
        if (rl::checkCollisionRecs(mouseRect, rect)) {
            r2d::drawRectangleRec(rect, style.hot_color);
        };
    //}

	if(rl::isMouseButtonPressed(RLMouseButton.LEFT)) {
		if(rl::checkCollisionPointRec(ctx.mouse_pos, rect)) {
			io::printfn("I pressed button '%s'", name);
			result = true;
		}
	}

    CInt font_size  = asstManager.getFont(style.font.name).baseSize;//rl::getFontDefault().baseSize;
	font_size = (int)(font_size * 1.5f);
    CInt label_size = rl::measureText(label.zstr_tcopy(), font_size);
	if(label) rl::drawText( 
		text: label.zstr_tcopy(),
		posX: (CInt)(rect.pos.x + (rect.width / 2 - (float)label_size / 2)),
		posY: (CInt)(rect.pos.y + (rect.height / 2 - (float)font_size / 2)),
		fontSize: font_size,
		color: rl::DARKGRAY
	);

    //ctx.next_mouse_query_time = ctx.time + NEXT_MOUSE_QUERY_DELAY;

	return result;
}

// end module imgui

// *****************************************************************************
// @deprecated 
// NOTE(HM) TODO(HM) move this to a better place, like a gui editor file
// this should be renamed to something like gui_editor because we already have a editor in the game
// #region ***************************** GUI EDITOR ****************************
module engine::gui::guieditor;

import thirdparty::raylib5::rl;
import thirdparty::raygui5::rgui;
import engine::logging::log;
import engine::sys::ctype;
import engine::misc;
import engine::gui;
import engine::tools;
import main;
import game;
//import engine::serialize::svs;
//import std::collections::list;

alias game = game::pContext;

const GUIE_MAJOR    = 0;
const GUIE_MINOR    = 1;
const GUIE_REVISION = 0;

macro bool drawButton(String text, RLVector2 pos) @local
{
    return rgui::button({pos.x, pos.y, 120, 30}, string::tformat("#191#%s", text).zstr_tcopy());
}

fn void open() @inline {
    if(game.guiActive == null) {
        log::error(Where.CONSOLE, "Cannot open gui editor because no gui is active.");
        return;
    }
    gui::ui_editGui.set("1");
}

fn void close() @inline {
    gui::ui_editGui.set("0");
    if(is_widget_debug_on()) disable_widget_debug();
}

fn bool is_opened() @inline {
    return gui::ui_editGui.getBool();
}

fn void enable_widget_debug()  @local @inline => gui::ui_debugDraw.set("1");
fn void disable_widget_debug() @local @inline => gui::ui_debugDraw.set("0");
fn bool is_widget_debug_on()   @local @inline => gui::ui_debugDraw.getBool();

fn bool enabled() @inline => gui::gpWindowManager.mode == EDITOR;
fn bool as_focus() @inline {
    return (enabled() && editor::isFocused(&game.editor));
}

fn void move_selected(GUIWidget* wgt)
{
    if(!wgt) return;
    
    float move_speed = 1.5f;
    if(rl::isKeyDown(rl::KEY_RIGHT)) {
        wgt.addToPositionV(misc::VEC_RIGHT * move_speed);
    }
    if(rl::isKeyDown(rl::KEY_LEFT)) {
        wgt.addToPositionV(misc::VEC_LEFT * move_speed);
    }
    if(rl::isKeyDown(rl::KEY_UP)) {
        wgt.addToPositionV(misc::VEC_UP * move_speed);
    }
    if(rl::isKeyDown(rl::KEY_DOWN)) {
        wgt.addToPositionV(misc::VEC_DOWN * move_speed);
    }
}

fn void update(GUIWindow* mng) 
{
    if(!mng || enabled() == false) return;
    
    foreach(wgt : mng.childWidgets) 
    {
        if(wgt.isSelected()) {
            if(rl::isKeyPressed(rl::KEY_ESCAPE)) {
                wgt.deselect();
            } else {
                move_selected(wgt);
            }
        }
    }
}

fn void drawWorldSpaceCoords()
{
    @todo();
    /*
	RLRectangle rec = self.bounds.toRect();

    // show MINIMUM_SIZE_IN_PIXELS
	int sz_ = misc::MINIMUM_SIZE_IN_PIXELS;
	r2d::@drawRect({500, 100, sz_, sz_}, rl::PURPLE);
    rl::drawText("MINIMUM_SIZE_IN_PIXELS", 500, 110, 10, rl::DARKGRAY);
    
    // draw a box representing the entire view area
    rl::drawRectangleLinesEx(rec, 2.5f, rl::RED);
    // draw world coords
    Vec2f scr_org, start, end, pox, poy;
    scr_org = {0,0};
    start   = scr_org;
    start.x += (0.010 * rec.width);
    start.y += (0.010 * rec.height);
    // x coord arrow
    end = start + misc::VEC_RIGHT * (0.10 * rec.width);
    misc::draw_arrow(start, end, rl::RED);
    // label x coords
    pox = end;
    pox.translateV(misc::VEC_RIGHT * (0.010f * rec.width) + 3);
    // Y coord arrow
    end = start + misc::VEC_DOWN * (0.10 * rec.height);
    misc::draw_arrow(start, end, rl::GREEN);
    // label y coords
    poy = end;
    poy.translateV(misc::VEC_DOWN  * (0.010f * rec.height) + 3);
    //
    String x_coord, y_coord;
    x_coord = string::tformat("[%s]", rec.width);
    y_coord = string::tformat("[%s]", rec.height);
    // drawText(ZString text, int posX, int posY, int fontSize, RLColor color)
    rl::drawText(x_coord.zstr_tcopy(), (int)pox.x, (int)pox.y, 10, rl::RED);
    rl::drawText(y_coord.zstr_tcopy(), (int)poy.x, (int)poy.y, 10, rl::RED);
    */
}

fn void draw(GUIWindow* mng) 
{
    if(!mng || enabled() == false) return;
    
    int scr_w, scr_h;
    scr_w = game.screen.w;
    scr_h = game.screen.h;
    
    float left_marging = 0.025f * scr_w;
    float top_margin   = 0.05f  * scr_h;
    
    String editor_version = string::tformat("GUI EDITOR v: %s.%s.%s", GUIE_MAJOR, GUIE_MINOR, GUIE_REVISION);
    rgui::label({left_marging, top_margin, 120, 30}, editor_version.zstr_tcopy());
    
    // gui debug on off
    if(drawButton("Gui Debug", {left_marging, top_margin * 2})) {
        if(is_widget_debug_on()) {
            disable_widget_debug();
        } else {
            enable_widget_debug();
        }
    }
    
     // gui saving 
    if(drawButton("Gui SAVE", {left_marging, top_margin * 3})) {
        log::info(CONSOLE, "Trying to save gui \"%s\" but that is still not possible.", mng.name);
    }
    
    // close editor
    if(drawButton("Gui CLOSE", {left_marging, top_margin * 4})) {
        close();
    }
}

// end_region GUI EDITOR **************************





