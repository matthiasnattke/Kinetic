import Testing
@testable import KineticCore

@Suite("Fremdtreiber")
struct ForeignDriverTests {
    private func list(_ state: String) -> String {
        """
        --- com.apple.system_extension.driver_extension
        enabled\tactive\tteamID\tbundleID (version)\tname\t[state]
        *\t*\tU86H28HG4S\tcom.touch-base.updd-system-extension-dext (1.4/0000.0000.9235)\tdext\t[\(state)]
        *\t*\t9D93Y2RD6L\tcom.3dconnexion.dext (1.2.262/1.2.262)\tdext\t[activated enabled]
        """
    }

    @Test func enabledExtensionIsFound() {
        #expect(ForeignDriver.driverExtensionActive(inSystemExtensionList: list("activated enabled")))
    }

    @Test func disabledOrOtherExtensionsAreIgnored() {
        #expect(!ForeignDriver.driverExtensionActive(inSystemExtensionList: list("activated disabled")))
        #expect(!ForeignDriver.driverExtensionActive(inSystemExtensionList: list("terminated waiting to uninstall on reboot")))
        #expect(!ForeignDriver.driverExtensionActive(inSystemExtensionList: ""))
    }

    @Test func helpersByPath() {
        #expect(ForeignDriver.isHelper(executablePath: "/Library/Application Support/UPDD/UPDD Daemon.app/Contents/MacOS/UPDD Daemon"))
        #expect(!ForeignDriver.isHelper(executablePath: "/Applications/Kinetic.app/Contents/MacOS/Kinetic"))
        #expect(ForeignDriverFinding().isEmpty)
    }
}
