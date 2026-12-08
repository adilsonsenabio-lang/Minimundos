#include "gdextension_interface.h"
typedef void *WinHandle;
__declspec(dllimport) WinHandle __stdcall CreateFileW(const unsigned short *, unsigned long, unsigned long, void *, unsigned long, unsigned long, WinHandle);
__declspec(dllimport) int __stdcall CloseHandle(WinHandle);
__declspec(dllimport) int __stdcall GetFileInformationByHandle(WinHandle, void *);
#define BAD ((WinHandle)(intptr_t)-1)
static WinHandle lease = BAD;
static GDExtensionInterfaceGetProcAddress proc;
static GDExtensionClassLibraryPtr library;
static void *class_name, *base_name, *empty_name, *empty_string, *path_name, *acquire_name, *release_name;
static GDExtensionTypeFromVariantConstructorFunc from_string;
static GDExtensionVariantFromTypeConstructorFunc to_bool;
static GDExtensionPtrDestructor destroy_string;
static GDExtensionInterfaceStringToUtf16Chars utf16;

static GDExtensionBool open_lease(const void *path_string) {
  if (lease != BAD) return 0;
  unsigned short path[1024];
  GDExtensionInt n=utf16(path_string,NULL,0);
  if(n<1 || n>=1024) return 0;
  utf16(path_string,(char16_t *)path,n);
  for (GDExtensionInt i=0;i<n;i++) {
    if (!path[i]) return 0;
    if (path[i]=='/') path[i]='\\';
  }
  path[n]=0;
  WinHandle h=CreateFileW(path,0xC0000000UL,0,NULL,4,0x00200080UL,NULL);
  if (h == BAD) return 0;
  unsigned long info[13];
  if (!GetFileInformationByHandle(h,info) || (info[0] & 0x410UL)) {
    CloseHandle(h);
    return 0;
  }
  lease=h;
  return 1;
}
static GDExtensionBool close_lease(void) {
  if (lease == BAD) return 0;
  if (!CloseHandle(lease)) return 0;
  lease=BAD;
  return 1;
}
static void gcall(void *op, GDExtensionClassInstancePtr instance, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr out, GDExtensionCallError *err) {
  (void)instance;
  GDExtensionBool result=0;
  err->error=GDEXTENSION_CALL_OK;
  int acquire=op!=NULL;
  if(argc!=acquire) {
    err->error=argc<acquire?GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS:GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
    err->expected=acquire;
  } else if(acquire) {
    const GDExtensionInterfaceVariantGetType get_type=(GDExtensionInterfaceVariantGetType)proc("variant_get_type");
    if(get_type(args[0])!=GDEXTENSION_VARIANT_TYPE_STRING) {
      err->error=GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;err->argument=0;err->expected=GDEXTENSION_VARIANT_TYPE_STRING;
    } else {
      void *path_value;
      from_string(&path_value,(GDExtensionVariantPtr)args[0]);
      result=open_lease(&path_value);
      destroy_string(&path_value);
    }
  } else result=close_lease();
  to_bool(out,&result);
}
static void pcall(void *op,GDExtensionClassInstancePtr instance,const GDExtensionConstTypePtr *args,GDExtensionTypePtr out) {
  (void)instance;
  *(GDExtensionBool *)out=op?open_lease(args[0]):close_lease();
}
static void free_noop(void *ud,GDExtensionClassInstancePtr inst) {(void)ud;(void)inst;}
static GDExtensionClassCreationInfo4 clazz;
static GDExtensionClassMethodInfo method;
static GDExtensionPropertyInfo bool_info, path_info;
static GDExtensionClassMethodArgumentMetadata arg_meta=GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
static void initialize(void *ud,GDExtensionInitializationLevel level) {
  (void)ud;
  if(level!=GDEXTENSION_INITIALIZATION_SCENE) return;
  const GDExtensionInterfaceStringNameNewWithLatin1Chars sn=(GDExtensionInterfaceStringNameNewWithLatin1Chars)proc("string_name_new_with_latin1_chars");
  sn(&class_name,"MiniMundosWinLease",0); sn(&base_name,"Object",0); sn(&empty_name,"",0); sn(&path_name,"path",0); sn(&acquire_name,"acquire_profile",0); sn(&release_name,"release_profile",0);
  ((GDExtensionInterfaceStringNewWithUtf8Chars)proc("string_new_with_utf8_chars"))(&empty_string,"");
  utf16=(GDExtensionInterfaceStringToUtf16Chars)proc("string_to_utf16_chars");
  const GDExtensionInterfaceVariantGetPtrDestructor get_dtor=(GDExtensionInterfaceVariantGetPtrDestructor)proc("variant_get_ptr_destructor");
  destroy_string=get_dtor(GDEXTENSION_VARIANT_TYPE_STRING);
  from_string=((GDExtensionInterfaceGetVariantToTypeConstructor)proc("get_variant_to_type_constructor"))(GDEXTENSION_VARIANT_TYPE_STRING);
  to_bool=((GDExtensionInterfaceGetVariantFromTypeConstructor)proc("get_variant_from_type_constructor"))(GDEXTENSION_VARIANT_TYPE_BOOL);
  clazz.is_abstract=1; clazz.is_exposed=1; clazz.free_instance_func=free_noop;
  ((GDExtensionInterfaceClassdbRegisterExtensionClass4)proc("classdb_register_extension_class4"))(library,&class_name,&base_name,&clazz);
  bool_info.type=GDEXTENSION_VARIANT_TYPE_BOOL; bool_info.name=&empty_name; bool_info.class_name=&empty_name; bool_info.hint_string=&empty_string;
  path_info=bool_info; path_info.type=GDEXTENSION_VARIANT_TYPE_STRING; path_info.name=&path_name;
  method.name=&acquire_name; method.method_userdata=(void*)1; method.call_func=gcall; method.ptrcall_func=pcall;
  method.method_flags=GDEXTENSION_METHOD_FLAG_NORMAL|GDEXTENSION_METHOD_FLAG_STATIC;
  method.has_return_value=1; method.return_value_info=&bool_info;
  method.argument_count=1; method.arguments_info=&path_info; method.arguments_metadata=&arg_meta;
  const GDExtensionInterfaceClassdbRegisterExtensionClassMethod reg=(GDExtensionInterfaceClassdbRegisterExtensionClassMethod)proc("classdb_register_extension_class_method");
  reg(library,&class_name,&method);
  method.name=&release_name; method.method_userdata=NULL; method.argument_count=0;
  reg(library,&class_name,&method);
}
static void deinitialize(void *ud,GDExtensionInitializationLevel level) {
 (void)ud;
 if(level!=GDEXTENSION_INITIALIZATION_SCENE) return;
 close_lease();
 ((GDExtensionInterfaceClassdbUnregisterExtensionClass)proc("classdb_unregister_extension_class"))(library,&class_name);
 const GDExtensionInterfaceVariantGetPtrDestructor get_dtor=(GDExtensionInterfaceVariantGetPtrDestructor)proc("variant_get_ptr_destructor");
 GDExtensionPtrDestructor d=get_dtor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
 d(&class_name);d(&base_name);d(&empty_name);d(&path_name);d(&acquire_name);d(&release_name);destroy_string(&empty_string);
}
__declspec(dllexport) GDExtensionBool minimundos_lease_init(GDExtensionInterfaceGetProcAddress p,GDExtensionClassLibraryPtr l,GDExtensionInitialization *init) {
 proc=p;library=l;
 init->minimum_initialization_level=GDEXTENSION_INITIALIZATION_SCENE;
 init->userdata=NULL;init->initialize=initialize;init->deinitialize=deinitialize;
 return 1;
}
