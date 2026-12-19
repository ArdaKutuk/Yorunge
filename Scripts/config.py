import plistlib
from pathlib import Path

def save(name, value):
    Path('Resources/'+name).write_bytes(plistlib.dumps(value))
for platform in ['Mac','Phone','Widget']:
    widget=platform=='Widget'
    base=dict(CFBundleDevelopmentRegion='tr',CFBundleDisplayName='Yörünge',CFBundleExecutable='$(EXECUTABLE_NAME)',CFBundleIdentifier='$(PRODUCT_BUNDLE_IDENTIFIER)',CFBundleName='Yörünge',CFBundlePackageType='XPC!' if widget else 'APPL',CFBundleShortVersionString='1.2.1' if platform=='Mac' else '1.0',CFBundleVersion='5' if platform=='Mac' else '1',CFBundleInfoDictionaryVersion='6.0')
    if not widget:
        base.update(NSCalendarsFullAccessUsageDescription='Seçtiğiniz takvimlerdeki etkinlikleri almak ve işaretlediğiniz planları yazmak için izin gerekiyor.', NSFaceIDUsageDescription='Yörünge ve finans kayıtlarının kilidini açmak için Face ID kullanılır.', CFBundleURLTypes=[dict(CFBundleURLSchemes=['yorunge'])])
    if platform=='Mac':
        base.update(NSAppleEventsUsageDescription='Seçtiğin Mail iletilerinin konusunu, gönderenini ve bağlantısını önizleyip görev olarak kaydetmek için izin gerekiyor.',CFBundleIconFile='Orbit.icns',LSMinimumSystemVersion='14.0',NSHighResolutionCapable=True)
        local=dict(base,CFBundleIdentifier='org.example.Yorunge',CFBundleExecutable='Yorunge')
        save('Mac.plist',local)
    else:
        base.update(WidgetGroup='$(YORUNGE_GROUP)')
        if widget:
            base.update(NSExtension=dict(NSExtensionPointIdentifier='com.apple.widgetkit-extension'))
        else:
            base.update(UILaunchScreen={},UIBackgroundModes=['remote-notification'],NSSupportsLiveActivities=True)
    save(platform+'Info.plist',base)
    if not widget:base.update(CloudContainer='$(YORUNGE_CLOUD)')
    save(platform+'Cloud.plist',base)
    ent={}
    if platform!='Mac':ent['com.apple.security.application-groups']=['$(YORUNGE_GROUP)']
    if not widget:
        ent['com.apple.developer.icloud-container-identifiers']=['$(YORUNGE_CLOUD)']
        ent['com.apple.developer.icloud-services']=['CloudKit']
        ent['com.apple.developer.aps-environment' if platform=='Mac' else 'aps-environment']='development'
    if platform=='Mac':ent.update({'com.apple.security.automation.apple-events':True,'com.apple.security.personal-information.calendars':True,'com.apple.security.files.user-selected.read-write':True,'com.apple.security.network.client':True})
    save(platform+'.entitlements',ent)
