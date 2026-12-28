/*

Apache License 2.0

Copyright (c) 2022 Peter G. (nephros)

Licensed under the Apache License, Version 2.0 (the "License"); you may not use
this file except in compliance with the License.  
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.

*/

import QtQuick 2.6
import Sailfish.Silica 1.0
import Nemo.Notifications 1.0
import Nemo.DBus 2.0
import Nemo.Ssu 1.1
import "pages"
import "cover"
import "components"
import "config/settings.js" as Settings

ApplicationWindow {
    id: app

    property bool developerMode: false
    property bool noGreeter: false

    allowedOrientations: Orientation.All

    /* detect closing of app, so can trigger a save */
    signal willQuit()
    Connections { target: __quickWindow; onClosing: willQuit() }

    /* post submit settings */
    property var config: Settings.config

    //readonly property string postScheme:   "sailfishos-bugreport-1" // for a custom Url handler
    readonly property string postScheme:    config.submit.scheme
    readonly property string postHost:      config.submit.host
    readonly property string postUri:       config.submit.uri
    readonly property string postCatBugs:   config.submit.category_bugs
    readonly property string postCatBeta:   config.submit.category_cbeta
    readonly property url postUrl:          postScheme + '://' + postHost + postUri

    /* info sources: */
    readonly property url osInfoFile:  config.sources.os
    readonly property url hwInfoFile:  config.sources.hw
    readonly property url pmInfoFile:  config.sources.pm
    readonly property url ssuInfoFile: config.sources.ssu
    readonly property url aasbtInfoFile: config.sources.aasbt
    readonly property url harpoonappInfoFile: config.sources.harpoonapp
    readonly property url harpoonappInfoFile2: config.sources.harpoonapp2

    BugInfo { id: bugInfo }

    /* read fileUrl from filesystem, assign to bugInfo according to what */
    function getInfo(fileUrl, what) {

        if (what == "ssu2" ) {
            var o = {
            "family": DeviceInfo.deviceFamily(),
            "model": DeviceInfo.deviceModel(),
            "variant": DeviceInfo.deviceVariant(),
            "mfg": DeviceInfo.displayName(DeviceInfo.DeviceManufacturer),
            "displayModel": DeviceInfo.displayName(DeviceInfo.DeviceModel),
            "displayDesc": DeviceInfo.displayName(DeviceInfo.DeviceDesignation)
            }
            bugInfo.setSsu2(o);
            return
        }

        var r = new XMLHttpRequest()
        r.open('GET', fileUrl);
        r.setRequestHeader('X-Requested-With', 'XMLHttpRequest');
        r.send();

        r.onreadystatechange = function(event) {
            if (r.readyState == XMLHttpRequest.DONE) {
                const result = {};
                const mods = {
                    "openrepos":    false,
                    "patchmanager": false,
                    "chum":         false,
                    "aasbt":        false,
                    "harpoonapp":   false
                }
                if (what == "aasbt") {
                    if (r.status == 200) {
                        mods.aasbt = true
                        console.info("AAS Bluetooth bridge detected!")
                    } else {
                        console.debug("AAS Bluetooth bridge:", r.status)
                        mods.aasbt = false
                    }
                }
                if (what == "harpoonapp") {
                    if (r.status == 200) {
                        mods.harpoonapp = true
                        console.info("Harpoon app detected!")
                    /*
                    } else {
                        console.debug("Harpoon app:", r.status)
                        mods.harpoonapp = false
                    */
                    }
                }
                r.response.split("\n").forEach(
                    function(line) {
                        // filter most of the uninteresting lines
                        if (line.length == 0 ) return;
                        if (line.charAt(0) == "#") return;
                        if (line.charAt(0) == "[") return;
                        if (/^password/.test(line) ) return; // lets not save this
                        if (/^username/.test(line) ) return; // lets not save this
                        const a = line.split("=");
                        const lkey = a[0];
                        const lvalue = a[1];
                        if (lkey){
                            // detect patchmanager
                            // TODO: we might discern between PM installed, and patches active, or just installed
                            // see Issue #7
                            if (what == "pm") {
                                if (lkey == "applied" && lvalue.length > 0) {
                                    mods.patchmanager = true
                                    console.info("Patchmanager detected!")
                                } else { return } // only interested in one line
                            }
                            // detect 3rd-party repos
                            if (what == "ssu") {
                              if (/^openrepos/.test(lkey) && mods.openrepos === false) {
                                  mods.openrepos = true;
                                  console.info("OpenRepos detected!")
                              }
                              if (/^sailfishos-chum/.test(lkey)) {
                                  mods.chum = true;
                                  console.info("Chum detected!")
                              }
                            }

                          result[lkey.toLowerCase()] = lvalue.toString().replace(/\"/g,"");
                        }
                    }
                );
                //console.info("gathered info:" , JSON.stringify(result,null,2));
                if (what == "os") bugInfo.setOs(result);
                if (what == "hw") bugInfo.setHw(result);
                if (what == "ssu") bugInfo.setSsu(result);
                if (mods.openrepos === true)    bugInfo.setMod("openrepos");
                if (mods.patchmanager === true) bugInfo.setMod("patchmanager");
                if (mods.chum === true)         bugInfo.setMod("chum");
                if (mods.aasbt === true)        bugInfo.setMod("aasbt");
                if (mods.harpoonapp === true)   bugInfo.setMod("harpoonapp");

            }
        }
    }


    Component.onCompleted: {
        // for sailjail
        Qt.application.version = "unreleased";
        console.info("Initialized", Qt.application.name, "version", Qt.application.version, "by", Qt.application.organization );
        console.debug("Parameters: " + Qt.application.arguments.join(" "))

        if (Qt.application.arguments.indexOf("-developermode") > -1) {
            developerMode = true
            console.info("Developer mode enabled!")
            console.debug("Loaded settings:", JSON.stringify(Settings,null, 2))
        }
        if (Qt.application.arguments.indexOf("-no-greeter") > -1) {
            noGreeter = true
            console.debug("Skipping Greeting banner")
        }
        /* LOAD ALL THE THINGS */
        getInfo(osInfoFile, "os");
        getInfo(hwInfoFile, "hw");
        getInfo(pmInfoFile, "pm");
        getInfo(ssuInfoFile, "ssu");
        getInfo(aasbtInfoFile, "aasbt");
        getInfo(harpoonappInfoFile, "harpoonapp");
        getInfo(harpoonappInfoFile2, "harpoonapp");
        getInfo("", "ssu2");
    }

    // Popup messages:
    Notification { id: smessage; isTransient: true; }
    function popup(s) {
        smessage.previewSummary = s
        smessage.urgency = 0;
        smessage.publish();
    }

    /*
     * Dbus listener for Topmenu quick action
    */
    readonly property string busname: (Qt.application.name === "QtQmlViewer") ? "Bugger" : Qt.application.name
    readonly property string ifaceVer: "1"
    DBusAdaptor { id: listener

        bus: DBus.SessionBus
        // we need to use the sailjail-registered service
        //service: "sailfishos-chum." + busname + ".ui"
        service: "sailfishos-chum." + busname
        //path:    "/ui"
        path:    "/sailfishos_chum" + "/" + busname + "/" + "ui"
        iface:   "sailfishos_chum." + busname + ifaceVer + ".ui"
        xml: [
            '<interface name="' + iface + '">',
            '  <method name="newBug" />',
            '</interface>',
            ].join('\n')

        function newBug() {
            console.info("App opened via Quick Action.")
            __silica_applicationwindow_instance.activate()
        }
        Component.onCompleted: console.debug(qsTr("DBus service %1 ready").arg(service))
    }

    initialPage: Component { MainPage{} }
    cover: CoverPage{}

}

// vim: ft=javascript expandtab ts=4 sw=4 st=4
