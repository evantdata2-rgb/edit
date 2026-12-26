#!/usr/bin/env python3
"""Generate a self-contained Xcode project referencing the separately installed Apple SDK.
The Apple-supplied Workflow Extension template remains the canonical configuration.
"""
from pathlib import Path
import hashlib,json
root=Path(__file__).resolve().parents[1]
objects={}
def ident(name):return hashlib.sha1(name.encode()).hexdigest()[:24].upper()
def q(s):return json.dumps(str(s),ensure_ascii=True)
def add(key,isa,**attrs):
 objects[ident(key)]={"isa":isa,**attrs};return ident(key)
def ref(name):return ident(name)
def fmt(v,level=0):
 tab="\t"*level
 if isinstance(v,dict):return "{\n"+"".join(tab+"\t"+k+" = "+fmt(x,level+1)+";\n" for k,x in v.items())+tab+"}"
 if isinstance(v,list):return "(\n"+"".join(tab+"\t"+fmt(x,level+1)+",\n" for x in v)+tab+")"
 if isinstance(v,int):return str(v)
 return q(v)
def file(key,path,kind):
 return add(key,"PBXFileReference",lastKnownFileType=kind,path=path,sourceTree="<group>")
def build(key,fil,**kw):return add(key,"PBXBuildFile",fileRef=fil,**kw)
def phase(key,isa,files,**kw):return add(key,isa,buildActionMask=2147483647,files=files,runOnlyForDeploymentPostprocessing=0,**kw)
swift=sorted(x.name for x in (root/"Extension").glob("*.swift"))
res=["index.html","engine.js","panel.js","sample.mp4"]
appfile=file("appswift","App.swift","sourcecode.swift")
extfiles=[file("ext"+x,x,"sourcecode.swift") for x in swift]
resfiles=[file("res"+x,x,{"html":"text.html","js":"sourcecode.javascript","mp4":"file"}[x.rsplit(".",1)[1]]) for x in res]
appinfo=file("appinfo","Info.plist","text.plist.xml");extinfo=file("extinfo","Info.plist","text.plist.xml");bridge=file("bridge","HostBridge.h","sourcecode.c.h")
appent=file("appent","Container.entitlements","text.plist.entitlements");extent=file("extent","Extension.entitlements","text.plist.entitlements")
cfgfile=file("cfg","Local.xcconfig","text.xcconfig")
appProduct=add("appProduct","PBXFileReference",explicitFileType="wrapper.application",includeInIndex=0,path="HIJLAN Studio.app",sourceTree="BUILT_PRODUCTS_DIR")
extProduct=add("extProduct","PBXFileReference",explicitFileType="wrapper.app-extension",includeInIndex=0,path="HIJLAN Studio Extension.appex",sourceTree="BUILT_PRODUCTS_DIR")
appGroup=add("appGroup","PBXGroup",children=[appfile,appinfo,appent],path="Container",sourceTree="<group>")
extGroup=add("extGroup","PBXGroup",children=extfiles+[extinfo,extent,bridge],path="Extension",sourceTree="<group>")
resGroup=add("resGroup","PBXGroup",children=resfiles,path="Resources",sourceTree="<group>")
products=add("products","PBXGroup",children=[appProduct,extProduct],name="Products",sourceTree="<group>")
main=add("main","PBXGroup",children=[appGroup,extGroup,resGroup,cfgfile,products],sourceTree="<group>")
appSources=phase("appSources","PBXSourcesBuildPhase",[build("buildApp",appfile)])
extSources=phase("extSources","PBXSourcesBuildPhase",[build("buildExt"+str(i),f) for i,f in enumerate(extfiles)])
appResources=phase("appResources","PBXResourcesBuildPhase",[])
extResources=phase("extResources","PBXResourcesBuildPhase",[build("buildRes"+str(i),f) for i,f in enumerate(resfiles)])
appFramework=phase("appFramework","PBXFrameworksBuildPhase",[])
extFramework=phase("extFramework","PBXFrameworksBuildPhase",[])
embed=phase("embed","PBXCopyFilesBuildPhase",[build("embedExt",extProduct,settings={"ATTRIBUTES":["RemoveHeadersOnCopy"]})],dstPath="",dstSubfolderSpec=13,name="Embed App Extensions")
proxy=add("proxy","PBXContainerItemProxy",containerPortal=ref("project"),proxyType=1,remoteGlobalIDString=ref("extTarget"),remoteInfo="HIJLAN Studio Extension")
dep=add("dep","PBXTargetDependency",target=ref("extTarget"),targetProxy=proxy)
def configs(key,settings):
 ids=[]
 for mode in ["Debug","Release"]:
  values=dict(settings,SWIFT_OPTIMIZATION_LEVEL="-Onone" if mode=="Debug" else "-O")
  ids.append(add(key+mode,"XCBuildConfiguration",buildSettings=values,name=mode,baseConfigurationReference=cfgfile))
 return add(key+"List","XCConfigurationList",buildConfigurations=ids,defaultConfigurationIsVisible=0,defaultConfigurationName="Release")
projectConfig=configs("project",{"MACOSX_DEPLOYMENT_TARGET":"13.0","SDKROOT":"macosx","SWIFT_VERSION":"5.0","CODE_SIGN_STYLE":"Automatic","CLANG_ENABLE_MODULES":"YES"})
appConfig=configs("app",{"PRODUCT_NAME":"HIJLAN Studio","PRODUCT_BUNDLE_IDENTIFIER":"com.hijlan.studio","INFOPLIST_FILE":"Container/Info.plist","CODE_SIGN_ENTITLEMENTS":"Container/Container.entitlements","GENERATE_INFOPLIST_FILE":"NO","LD_RUNPATH_SEARCH_PATHS":["$(inherited)","@executable_path/../Frameworks"],"ENABLE_APP_SANDBOX":"YES"})
extConfig=configs("extension",{"PRODUCT_NAME":"HIJLAN Studio Extension","PRODUCT_BUNDLE_IDENTIFIER":"com.hijlan.studio.workflow","INFOPLIST_FILE":"Extension/Info.plist","CODE_SIGN_ENTITLEMENTS":"Extension/Extension.entitlements","GENERATE_INFOPLIST_FILE":"NO","SKIP_INSTALL":"YES","ENABLE_APP_SANDBOX":"YES","APPLICATION_EXTENSION_API_ONLY":"YES","ADDITIONAL_SDKS":"$(HIJLAN_SDK_ROOT)","FRAMEWORK_SEARCH_PATHS":["$(inherited)","$(HIJLAN_SDK_ROOT)/Library/Frameworks"],"HEADER_SEARCH_PATHS":["$(inherited)","$(HIJLAN_SDK_ROOT)/usr/include"],"LIBRARY_SEARCH_PATHS":["$(inherited)","$(HIJLAN_SDK_ROOT)/usr/lib"],"SWIFT_OBJC_BRIDGING_HEADER":"Extension/HostBridge.h","OTHER_LDFLAGS":["$(inherited)","-lProExtension","-framework","ProExtensionHost","-Xlinker","-e","-Xlinker","_ProExtensionMain"],"LD_RUNPATH_SEARCH_PATHS":["$(inherited)","@executable_path/../Frameworks","@executable_path/../../../../Frameworks"]})
app=add("appTarget","PBXNativeTarget",buildConfigurationList=appConfig,buildPhases=[appSources,appFramework,appResources,embed],buildRules=[],dependencies=[dep],name="HIJLAN Studio",productName="HIJLAN Studio",productReference=appProduct,productType="com.apple.product-type.application")
ext=add("extTarget","PBXNativeTarget",buildConfigurationList=extConfig,buildPhases=[extSources,extFramework,extResources],buildRules=[],dependencies=[],name="HIJLAN Studio Extension",productName="HIJLAN Studio Extension",productReference=extProduct,productType="com.apple.product-type.app-extension")
project=add("project","PBXProject",attributes={"LastUpgradeCheck":1600},buildConfigurationList=projectConfig,compatibilityVersion="Xcode 14.0",developmentRegion="en",hasScannedForEncodings=0,knownRegions=["en","Base"],mainGroup=main,productRefGroup=products,projectDirPath="",projectRoot="",targets=[app,ext])
projectdir=root/"HIJLAN Studio.xcodeproj";projectdir.mkdir(exist_ok=True)
body={"archiveVersion":1,"classes":{},"objectVersion":56,"objects":objects,"rootObject":project}
(projectdir/"project.pbxproj").write_text("// !$*UTF8*$!\n"+fmt(body)+"\n")
scheme=projectdir/"xcshareddata"/"xcschemes";scheme.mkdir(parents=True,exist_ok=True)
(scheme/"HIJLAN Studio.xcscheme").write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1600" version="1.7">
<BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{app}" BuildableName="HIJLAN Studio.app" BlueprintName="HIJLAN Studio" ReferencedContainer="container:HIJLAN Studio.xcodeproj"/></BuildActionEntry></BuildActionEntries></BuildAction>
<LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{app}" BuildableName="HIJLAN Studio.app" BlueprintName="HIJLAN Studio" ReferencedContainer="container:HIJLAN Studio.xcodeproj"/></BuildableProductRunnable></LaunchAction>
<ProfileAction buildConfiguration="Release"/><AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
''')
print("Generated",projectdir)
