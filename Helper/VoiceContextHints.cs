using System;
using System.Collections.Generic;
using System.Text.RegularExpressions;
partial class VoicePTT {
 // Only fixed categories from the readiness label can affect hints. Never use
 // a target, player name, quest text or clipboard body as a custom term.
 static string recordingHints="General";
 const string GeneralTerms="Wailing Caverns, copper ore, coarse stone, Deadmines, Ironforge, linen cloth, mana, Sungrass, hearthstone";
 const string TradeTerms="copper ore, coarse stone, linen cloth, healing potion, light leather, silverleaf, peacebloom, Sungrass";
 const string DungeonTerms="Wailing Caverns, Deadmines, Shadowfang Keep, mana, healer, aggro, tank, DPS, cooldown, dispel, interrupt";
 const string QuestTerms="Wailing Caverns, Deadmines, Ironforge, Thunder Bluff, Orgrimmar, hearthstone, quest, mana";
 static string HintProfile(ref string display) {
  if(String.IsNullOrEmpty(display))return "General";
  foreach(string profile in new[]{"Manual","Trade","Dungeon","Quest","Number"}){
   string suffix=" ["+profile+"]";
   if(display.EndsWith(suffix,StringComparison.Ordinal)){
    display=display.Substring(0,display.Length-suffix.Length);
    return profile;
   }
  }
  return display=="Trade"?"Trade":"General";
 }
 static string SessionTerms(string profile,string saved) {
  saved=saved??"";
  if(profile=="Manual"||profile=="Number")return saved;
  string additions=profile=="Trade"?TradeTerms:profile=="Dungeon"?DungeonTerms:profile=="Quest"?QuestTerms:GeneralTerms;
  if(String.IsNullOrWhiteSpace(saved))return additions;
  // Keep the user's complete list first. The worker applies its 125-byte
  // prompt cap after deduplication. Never rewrite, sort or truncate settings.
  var seen=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
  foreach(var part in saved.Split(','))seen.Add(Regex.Replace(part.Trim(),@"\s+"," "));
  string result=saved;
  foreach(var term in additions.Split(',')){
   string item=term.Trim();
   if(!seen.Add(item))continue;
   string attempt=result+", "+item;
   if(!ValidVocabulary(attempt))break;
   result=attempt;
  }
  return result;
 }
 static void TestContextHints(){
  string label="PadChat draft [Dungeon]";
  if(HintProfile(ref label)!="Dungeon"||label!="PadChat draft")throw new Exception("Draft label");
  label="Trade [Manual]";
  if(HintProfile(ref label)!="Manual"||label!="Trade")throw new Exception("Manual precedence");
  label="Whisper Friend";
  if(HintProfile(ref label)!="General"||label!="Whisper Friend")throw new Exception("Whisper label");
  foreach(string option in new[]{"Trade","Dungeon","General","Quest","Number","Manual"}){
   string custom="Copper Ore, Friendly-Realm";
   string terms=SessionTerms(option,custom);
   if(!ValidVocabulary(terms)||!terms.StartsWith(custom,StringComparison.Ordinal)||terms.Contains(", copper ore"))throw new Exception("Custom terms lost or duplicated");
   if((option=="Number"||option=="Manual")&&terms!=custom)throw new Exception("Manual list changed");
   if(!ValidVocabulary(SessionTerms(option,"")))throw new Exception("Invalid hint list");
  }
  string full=String.Join(",",new string[33]).Replace(",","a,").TrimEnd(',');
  if(SessionTerms("General",full)!=full||SessionTerms("General","")!=GeneralTerms)throw new Exception("Count limit");
  Console.WriteLine("PASS: speech hint selection, personal priority, numeric and manual isolation.");
 }
}
