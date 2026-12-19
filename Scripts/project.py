"""Generate stable OpenStep project identifiers and shared schemes without third-party tools."""
from pathlib import Path
import hashlib,json
from xml.etree.ElementTree import Element,SubElement,indent,tostring
project=Path("Yorunge.xcodeproj")
schemes=project/"xcshareddata/xcschemes"
schemes.mkdir(parents=True,exist_ok=True)
objects={}
def uid(s):return hashlib.sha256(s.encode()).hexdigest()[:24].upper()
def put(key,isa,**attrs):
    objects[uid(key)]=dict(isa=isa,**attrs)
    return uid(key)
def configurations(name,options):
    configs=[]
    for mode in ['Debug','Release','Cloud']:
        values=dict(options)
        values.update(SWIFT_OPTIMIZATION_LEVEL='-O' if mode=='Release' else '-Onone')
        if name in ['Mac','Phone','Widget']:
            cloud=mode=='Cloud'
            values.update(INFOPLIST_FILE='Resources/'+name+('Cloud' if cloud else 'Info')+'.plist')
            if cloud:values['CODE_SIGN_ENTITLEMENTS']='Resources/'+name+'.entitlements'
        configs.append(put(name+mode,'XCBuildConfiguration',name=mode,buildSettings=values))
    return put(name+'Configs','XCConfigurationList',buildConfigurations=configs,defaultConfigurationName='Release',defaultConfigurationIsVisible=0)
sources=sorted([str(p) for folder in ['App','Core','Data','Domain','Features','SharedUI'] for p in Path(folder).glob('*.swift')])
widgets=['Widgets/Attributes.swift','Widgets/YorungeWidgets.swift']
ui=['UITests/YorungeTests.swift']
resources=['Resources/Holidays.json','Resources/Orbit.png','Resources/Travel.png','Resources/Opening.mp4','Resources/Orbit.icns','Resources/Assets.xcassets']
refs={}
for f in sources+widgets+ui+resources:
    refs[f]=put(f,'PBXFileReference',path=f,sourceTree='<group>',lastKnownFileType='sourcecode.swift' if f.endswith('swift') else {'.json':'text.json','.png':'image.png','.mp4':'file','.icns':'image.icns','.xcassets':'folder.assetcatalog'}[Path(f).suffix])
names=dict(Mac='YorungeMac',Phone='YorungePhone',Widget='YorungeWidgets',MacUI='YorungeMacUI',PhoneUI='YorungePhoneUI')
products=[]
targets=[]
def buildfile(name,f):return put(name+f,'PBXBuildFile',fileRef=refs[f])
def dependency(name,target):
    proxy=put(name+'proxy','PBXContainerItemProxy',containerPortal=uid('root'),proxyType=1,remoteGlobalIDString=uid(target),remoteInfo=names[target])
    return put(name+'dep','PBXTargetDependency',target=uid(target),targetProxy=proxy)
for target,name in names.items():
    mac=target.startswith('Mac')
    test=target.endswith('UI')
    widget=target=='Widget'
    ext='xctest' if test else 'appex' if widget else 'app'
    product=put(target+'product','PBXFileReference',path=name+'.'+ext,explicitFileType='wrapper.cfbundle' if test else 'wrapper.app-extension' if widget else 'wrapper.application',sourceTree='BUILT_PRODUCTS_DIR')
    products.append(product)
    settings=dict(PRODUCT_NAME=name,SDKROOT='macosx' if mac else 'iphoneos',SUPPORTED_PLATFORMS='macosx' if mac else 'iphoneos iphonesimulator',PRODUCT_BUNDLE_IDENTIFIER='$(YORUNGE_ID)'+('.widgets' if widget else '.'+name if test else ''),LD_RUNPATH_SEARCH_PATHS=['$(inherited)','@executable_path/../Frameworks' if mac else '@executable_path/Frameworks','@executable_path/../../Frameworks'])
    if target=='Phone':settings.update(ASSETCATALOG_COMPILER_APPICON_NAME='AppIcon')
    if not mac:settings.update(TARGETED_DEVICE_FAMILY='1')
    if widget:settings.update(SKIP_INSTALL='YES',APPLICATION_EXTENSION_API_ONLY='YES')
    files=ui if test else widgets if widget else sources+([] if mac else widgets[:1])
    phases=[put(target+'source','PBXSourcesBuildPhase',files=[buildfile(target,f) for f in files],buildActionMask=2147483647,runOnlyForDeploymentPostprocessing=0),
            put(target+'links','PBXFrameworksBuildPhase',files=[],buildActionMask=2147483647,runOnlyForDeploymentPostprocessing=0),
            put(target+'res','PBXResourcesBuildPhase',files=[] if widget or test else [buildfile(target,f) for f in resources if not f.endswith('.xcassets' if mac else '.icns')],buildActionMask=2147483647,runOnlyForDeploymentPostprocessing=0)]
    deps=[]
    if target=='Phone':
        copy=put('embed','PBXBuildFile',fileRef=uid('Widgetproduct'),settings=dict(ATTRIBUTES=['RemoveHeadersOnCopy']))
        phases.append(put('extensions','PBXCopyFilesBuildPhase',name='Embed App Extensions',files=[copy],buildActionMask=2147483647,dstPath='',dstSubfolderSpec=13,runOnlyForDeploymentPostprocessing=0))
        deps=[dependency(target,'Widget')]
    if test:
        deps=[dependency(target,target[:-2])]
        settings.update(TEST_TARGET_NAME=names[target[:-2]],GENERATE_INFOPLIST_FILE='YES')
    targets.append(put(target,'PBXNativeTarget',name=name,productName=name,productReference=product,dependencies=deps,buildPhases=phases,buildRules=[],buildConfigurationList=configurations(target,settings),productType='com.apple.product-type.'+('bundle.ui-testing' if test else 'app-extension' if widget else 'application')))
pg=put('products','PBXGroup',name='Products',children=products,sourceTree='<group>')
main=put('main','PBXGroup',children=list(refs.values())+[pg],sourceTree='<group>')
config=configurations('Project',dict(SWIFT_VERSION='5.0',IPHONEOS_DEPLOYMENT_TARGET='17.0',MACOSX_DEPLOYMENT_TARGET='14.0',YORUNGE_ID='org.example.Yorunge',YORUNGE_CLOUD='iCloud.$(YORUNGE_ID)',YORUNGE_GROUP='group.$(YORUNGE_ID)',CODE_SIGN_STYLE='Automatic',CLANG_ENABLE_MODULES='YES',DEVELOPMENT_TEAM=''))
root=put('root','PBXProject',buildConfigurationList=config,compatibilityVersion='Xcode 14.0',developmentRegion='tr',knownRegions=['tr','Base','en'],mainGroup=main,productRefGroup=pg,projectDirPath='',projectRoot='',targets=targets)
def encode(x):
    if isinstance(x,dict):return '{\n'+''.join(k+' = '+encode(v)+';\n' for k,v in x.items())+'}'
    if isinstance(x,list):return '('+', '.join(map(encode,x))+')'
    if isinstance(x,int):return str(x)
    return json.dumps(x)
(project/'project.pbxproj').write_text('// !$*UTF8*$!\n'+encode(dict(archiveVersion=1,classes={},objectVersion=56,objects=objects,rootObject=root)))
def ref(node,t):
    SubElement(node,'BuildableReference',BuildableIdentifier='primary',BlueprintIdentifier=uid(t),BuildableName=names[t]+('.xctest' if t.endswith('UI') else '.app'),BlueprintName=names[t],ReferencedContainer='container:Yorunge.xcodeproj')
for t in ['Mac','Phone']:
    scheme=Element('Scheme',version='1.7')
    entries=SubElement(SubElement(scheme,'BuildAction',parallelizeBuildables='YES',buildImplicitDependencies='YES'),'BuildActionEntries')
    for x in [t,t+'UI']:
        yes='YES' if x==t else 'NO'
        ref(SubElement(entries,'BuildActionEntry',buildForTesting='YES',buildForRunning=yes,buildForProfiling=yes,buildForArchiving=yes,buildForAnalyzing=yes),x)
    test=SubElement(scheme,'TestAction',buildConfiguration='Debug',selectedDebuggerIdentifier='Xcode.DebuggerFoundation.Debugger.LLDB',selectedLauncherIdentifier='Xcode.DebuggerFoundation.Launcher.LLDB')
    ref(SubElement(SubElement(test,'Testables'),'TestableReference',skipped='NO'),t+'UI')
    launch=SubElement(scheme,'LaunchAction',buildConfiguration='Debug',selectedDebuggerIdentifier='Xcode.DebuggerFoundation.Debugger.LLDB',selectedLauncherIdentifier='Xcode.DebuggerFoundation.Launcher.LLDB',launchStyle='0')
    ref(SubElement(launch,'BuildableProductRunnable',runnableDebuggingMode='0'),t)
    SubElement(scheme,'AnalyzeAction',buildConfiguration='Debug')
    SubElement(scheme,'ArchiveAction',buildConfiguration='Release')
    indent(scheme)
    (schemes/(names[t]+'.xcscheme')).write_bytes(tostring(scheme,encoding='utf-8',xml_declaration=True))
