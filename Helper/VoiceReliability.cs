using System;
using System.IO;
using System.Text;
using System.Collections.Generic;
using System.Text.RegularExpressions;
using System.Windows.Forms;

partial class VoicePTT {
 static readonly HashSet<int> blockedKeys=new HashSet<int>();
 static readonly Dictionary<string,string> chatWords=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
 static bool VoiceConflict(){foreach(int k in blockedKeys)if(k==1||k==2||k==5||k==10||k==11)return true;return false;}
 static void ReadReliabilitySettings(string path){
  blockedKeys.Clear();chatWords.Clear();
  if(new FileInfo(path).Length>4*1024*1024)return;
  string contents;
  using(var f=new FileStream(path,FileMode.Open,FileAccess.Read,FileShare.ReadWrite|FileShare.Delete))
  using(var reader=new StreamReader(f,Encoding.UTF8,true))contents=reader.ReadToEnd();
  // The device is independent of the microphone and the versioned PTT wire.
  var pref=Regex.Matches(contents,@"\[""voiceControllerDevice""\]\s*=\s*""(AUTO|PS4|PS5|XINPUT)""");
  ApplyVoiceDevice(pref.Count==1?pref[0].Groups[1].Value:"AUTO");
  var keys=Regex.Match(contents,@"\[""voiceBlockedKeys""\]\s*=\s*""([0-9,]{1,40})""");
  foreach(string k in keys.Groups[1].Value.Split(',')){int n;if(int.TryParse(k,out n)&&n>=1&&n<=12)blockedKeys.Add(n);}
  var saved=Regex.Match(contents,@"\[""chatWordPairs""\]\s*=\s*""([a-zA-Z',= -]{1,8000})""");
  foreach(var pair in saved.Groups[1].Value.Split(',')){
   if(chatWords.Count==60)break;
   var m=Regex.Match(pair,@"\A([a-zA-Z][a-zA-Z'-]{0,59})=([a-zA-Z][a-zA-Z'-]{0,59})\z");
   if(m.Success)chatWords[m.Groups[1].Value]=m.Groups[2].Value;
  }
 }
 static string FinalChatText(string input,string route,bool test){
  if(test||String.IsNullOrEmpty(route)||route.StartsWith("/search ")||!ValidPrefix(route)||String.IsNullOrEmpty(input)||chatWords.Count==0)return input;
  return Regex.Replace(input,@"[\p{L}\p{M}\p{N}_'-]+",delegate(Match m){string v;return chatWords.TryGetValue(m.Value,out v)?v:m.Value;});
 }
 static bool PlainClipboard(){
  var data=Clipboard.GetDataObject();if(data==null)return true;
  foreach(string format in data.GetFormats(false)){
   if(format==DataFormats.UnicodeText||format==DataFormats.Text||format==DataFormats.OemText||format==DataFormats.Locale||format==DataFormats.StringFormat)continue;
   // Avoid destroying non-text data. Standard Windows text often carries private metadata.
   if(format==DataFormats.FileDrop||format==DataFormats.Bitmap||format==DataFormats.Dib||format==DataFormats.Rtf||format==DataFormats.Html||format=="PNG")return false;
  }
  return data.GetFormats(false).Length==0||Clipboard.ContainsText();
 }
 static void TestReliability(){
  string path=Path.GetTempFileName();
  try{
   foreach(var device in new[]{"PS4","PS5","XINPUT","AUTO","invalid"}){
    File.WriteAllText(path,"[\"voiceControllerDevice\"] = \""+device+"\",");
    ReadReliabilitySettings(path);
    if(voiceDevice!=(device=="invalid"?"AUTO":device))throw new Exception("Device preference load failed");
   }
   File.WriteAllText(path,"[\"voiceBlockedKeys\"] = \"1,12\", [\"chatWordPairs\"] = \"hoard=Horde\"");ReadReliabilitySettings(path);
   if(!VoiceConflict()||!blockedKeys.Contains(12)||ValidPrefix("/invite")||ValidPrefix("/ck voiceinvite"))throw new Exception("Voice routing regression");
   foreach(string phrase in new[]{"Invite please","Invite me!","Invite Alex","Please invite me"})
    if(FinalChatText(phrase,"/p",false)!=phrase)throw new Exception("Speech must be plain text");
   if(FinalChatText("For the hoard! hoarder","/p",false)!="For the Horde! hoarder"||FinalChatText("hoard","/search 2",false)!="hoard"||FinalChatText("hoard","/s",true)!="hoard")throw new Exception("Correction scope");
   Console.WriteLine("PASS: plain speech, corrections, field isolation and conflict flags");
  }finally{File.Delete(path);chatWords.Clear();blockedKeys.Clear();}
 }
}
