#include "NuxCore/Character/NUni.h"
#include <cassert>
#include <cstring>
#include <cstdio>
using namespace nux;
static void test_roundtrip(const char *utf8, const unsigned int *utf32, size_t n32) {
  unsigned int out32[64]; const unsigned char *s=(const unsigned char*)utf8; const unsigned char *se=s+strlen(utf8);
  unsigned int *t32=out32; ConversionResult r=ConvertUTF8toUTF32(&s,se,&t32,out32+64,lenientConversion);
  assert(r==conversionOK); assert((size_t)(t32-out32)==n32);
  for(size_t i=0;i<n32;i++) assert(out32[i]==utf32[i]);
  unsigned char back[64]; unsigned int *s32=out32; unsigned int *e32=t32; unsigned char *bt=back;
  r=ConvertUTF32toUTF8((const unsigned int**)&s32,e32,&bt,back+64,lenientConversion);
  assert(r==conversionOK); assert((size_t)(bt-back)==strlen(utf8)); assert(memcmp(back,utf8,strlen(utf8))==0);
  wchar_t u16[64]; wchar_t *u16t=u16; s=(const unsigned char*)utf8;
  r=ConvertUTF8toUTF16(&s,se,&u16t,u16+64,lenientConversion); assert(r==conversionOK);
  unsigned char back8[64]; unsigned char *b8=back8; const wchar_t *u16s=u16;
  r=ConvertUTF16toUTF8(&u16s,u16t,&b8,back8+64,lenientConversion); assert(r==conversionOK);
  assert((size_t)(b8-back8)==strlen(utf8)); assert(memcmp(back8,utf8,strlen(utf8))==0);
  unsigned int out32b[64]; unsigned int *t32b=out32b; u16s=u16;
  r=ConvertUTF16toUTF32(&u16s,u16t,&t32b,out32b+64,lenientConversion); assert(r==conversionOK);
  assert((size_t)(t32b-out32b)==n32); for(size_t i=0;i<n32;i++) assert(out32b[i]==utf32[i]);
}
int main(){
  unsigned int a[]={0x41,0xE9,0x20AC,0x1F600,0x10FFFF};
  test_roundtrip("A\xC3\xA9\xE2\x82\xAC\xF0\x9F\x98\x80\xF4\x8F\xBF\xBF",a,5);
  unsigned int small[1]; const unsigned char *s=(const unsigned char*)"\xF0\x9F\x98\x80"; unsigned int *t=small;
  assert(ConvertUTF8toUTF32(&s,s+4,&t,small,lenientConversion)==targetExhausted);
  wchar_t small16[1]; wchar_t *t16=small16; s=(const unsigned char*)"\xF0\x9F\x98\x80";
  assert(ConvertUTF8toUTF16(&s,s+4,&t16,small16+1,lenientConversion)==targetExhausted);
  wchar_t bad[1]={0xD800}; unsigned char out[8]; unsigned char *o=out; const wchar_t *b=bad;
  assert(ConvertUTF16toUTF8(&b,bad+1,&o,out+8,strictConversion)==sourceIllegal);
  b=bad; o=out; assert(ConvertUTF16toUTF8(&b,bad+1,&o,out+8,lenientConversion)==conversionOK);
  assert(out[0]==0xEF && out[1]==0xBF && out[2]==0xBD);
  s=(const unsigned char*)"\xC0\xAF"; unsigned int out32[4]; unsigned int *o32=out32;
  assert(ConvertUTF8toUTF32(&s,s+2,&o32,out32+4,lenientConversion)==sourceIllegal);
  assert(isLegalUTF8Sequence((const unsigned char*)"abc",(const unsigned char*)"abc"+3));
  assert(!isLegalUTF8Sequence((const unsigned char*)"\xFF",(const unsigned char*)"\xFF"+1));
  const char *end=nullptr; assert(tr_utf8_validate("ok",-1,&end) && end[0]=='\0');
  assert(!tr_utf8_validate("a\xFF",-1,&end) && *end==(char)0xFF);
  // truncated UTF-8
  s=(const unsigned char*)"\xE2\x82"; o32=out32;
  assert(ConvertUTF8toUTF32(&s,s+2,&o32,out32+4,lenientConversion)==sourceExhausted);
  puts("nuni clean-room tests: OK");
  return 0;
}
