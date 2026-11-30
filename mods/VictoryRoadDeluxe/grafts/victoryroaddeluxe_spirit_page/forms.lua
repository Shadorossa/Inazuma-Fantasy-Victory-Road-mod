-- A piece of the Spirit page block (spirit_page.lua): the page follows the player page's form state (parts/forms.lua of
-- graft victoryroaddeluxe_player_page): a player with both halves shows the Mix while the chosen form wears the miximax,
-- and the form badge shows both halves' glyphs, the shown one lit.
  local S = VictoryRoadDeluxe.spirit_page
  local G = VictoryRoadDeluxe.player_page   -- the player page block's table (its graft runs first)

  if type(G) == "table" then
    -- The half the chosen form shows for a player with both halves: the Mix while it wears the miximax and the Mix
    -- half's form is open (true), else the Spirit (false); nil without both halves or a chosen form.
    function S.form_view(card)
      local f = type(G.shown_form) == "function" and G.shown_form() or nil
      if f == nil or card == 0 or not S.slots.can_switch(card) then
        return nil
      end
      return G.fused(f) and not G.slot_form_locked(card, "mix")
    end

    -- The player page's form changed: the shown half is read again.
    function G.spirit_form_follow(why)
      if S.shown_type ~= S.page_type() then
        return
      end
      local card = S.selected_chara(nil)
      if card ~= 0 then
        S.log("form follow", tostring(why))
        S.show(card)
      end
    end

    -- The badge of a player with both halves on the Spirit page: Mix and Spirit glyphs, the shown one lit (a half whose
    -- form is level-locked stays dim); nil elsewhere (the form glyphs).
    function G.spirit_form_badge()
      if G.ptype ~= S.page_type() then
        return nil
      end
      local card = S.selected_chara(nil)
      local halves = card ~= 0 and S.slots.of(card) or nil
      if halves == nil or halves.aura == 0 or halves.mix == 0 then
        return nil
      end
      local mix_locked, aura_locked = G.slot_form_locked(card, "mix"), G.slot_form_locked(card, "aura")
      local mix_type = VictoryRoadDeluxe.spirit_card.aura_type(halves.mix)
      local aura_type = VictoryRoadDeluxe.spirit_card.aura_type(halves.aura)
      local glyphs = {G.slot_glyph(mix_type, S.mix_view and not mix_locked), G.slot_glyph(aura_type, not S.mix_view and not aura_locked)}
      return glyphs, string.format("spirit:%s:%s:%s:%s:%s", S.mix_view and "m" or "a", tostring(mix_type), tostring(aura_type),
        tostring(mix_locked), tostring(aura_locked))
    end
  end
