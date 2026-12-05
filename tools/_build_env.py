"""Prints shell assignments from GameBuild.json and patches real AdMob app ids into native files."""
import json, re
b = json.load(open('GameBuild.json'))
print(f"VER={b['version']}; NUM={b['buildNumber']}; TEAM={b['appleTeamId']}")
d = {'ADMOB_ANDROID_INTERSTITIAL': 'admobAndroidInterstitial', 'ADMOB_IOS_INTERSTITIAL': 'admobIosInterstitial',
     'ADMOB_ANDROID_REWARDED': 'admobAndroidRewarded', 'ADMOB_IOS_REWARDED': 'admobIosRewarded',
     'ADMOB_ANDROID_BANNER': 'admobAndroidBanner', 'ADMOB_IOS_BANNER': 'admobIosBanner'}
print('DEFS="' + ' '.join(f'--dart-define={k}={b.get(v, "")}' for k, v in d.items()) + '"')
for f, key in (('android/app/src/main/AndroidManifest.xml', 'admobAndroidAppId'), ('ios/Runner/Info.plist', 'admobIosAppId')):
    v = b.get(key, '')
    if v:
        s = open(f).read()
        open(f, 'w').write(re.sub(r'ca-app-pub-\d+~\d+', v, s))
