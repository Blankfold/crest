/// The key strings the Abitur BW profile stores in workspaces (PLAN §5.1, §5.5). Stored in
/// user files: never rename one without a migration.
///
/// Every key here is listed in `Scripts/profile-guard.sh`, so none can leak into generic code
/// (checked by `AbiturBWGuardTests`).
public enum AbiturBWKeys {
    /// `Enrollment.levelKey` (R-03).
    public enum Level {
        public static let leistungsfach = "lf"
        public static let basisfach = "basis"
        public static let wahlbereich = "wahl"

        public static let all = [leistungsfach, basisfach, wahlbereich]
    }

    /// `Assessment.kindKey` (D-03, §5.5).
    public enum Kind {
        public static let klausur = "klausur"
        public static let test = "test"
        public static let gfs = "gfs"
        public static let other = "other"
        public static let written = "abi.written"
        public static let kommunikation = "abi.kommunikation"
        public static let practical = "abi.practical"
        public static let oral = "abi.oral"
        public static let oralAdditional = "abi.oral.additional"
        public static let oralPractical = "abi.oral.practical"

        public static let all = [
            klausur, test, gfs, other, written, kommunikation, practical, oral, oralAdditional,
            oralPractical,
        ]

        /// The Abitur exam parts, in the order the report shows them.
        public static let examParts = [written, kommunikation, practical, oral, oralPractical, oralAdditional]
    }

    /// `SubjectTemplate.tags` (§5.5). Exactly one Aufgabenfeld tag and one of
    /// `pflicht`/`wahl` per catalog subject (V-13).
    public enum Tag {
        public static let aufgabenfeld1 = "af1"
        public static let aufgabenfeld2 = "af2"
        public static let aufgabenfeld3 = "af3"
        /// In no Aufgabenfeld.
        public static let noAufgabenfeld = "none"
        public static let pflicht = "pflicht"
        public static let wahl = "wahl"
        /// A foreign language begun by Klasse 8 at the latest (R-06.2).
        public static let fremdsprache = "fremdsprache"
        /// A late-starting foreign language (oral exam option, R-13).
        public static let fremdspracheSpaet = "fremdsprache-spaet"
        public static let naturwissenschaft = "naturwissenschaft"
        /// May be the second science next to a natural science (R-06.4, V-10).
        public static let nwtInformatik = "nwt-informatik"
        public static let kunstMusik = "kunst-musik"
        public static let deutsch = "deutsch"
        public static let mathematik = "mathematik"
        public static let geschichte = "geschichte"
        public static let geoGK = "geo-gk"
        public static let sport = "sport"
        public static let lut = "lut"
        public static let wirtschaft = "wirtschaft"
        /// Can only be taken for two courses (V-07).
        public static let max2Courses = "max2courses"

        public static let aufgabenfelder = [aufgabenfeld1, aufgabenfeld2, aufgabenfeld3, noAufgabenfeld]
    }

    /// `Subject.catalogKey`.
    public enum Subject {
        public static let deutsch = "deutsch"
        public static let englisch = "englisch"
        public static let franzoesisch = "franzoesisch"
        public static let latein = "latein"
        public static let griechisch = "griechisch"
        public static let spanisch = "spanisch"
        public static let italienisch = "italienisch"
        public static let russisch = "russisch"
        public static let spanischSpaet = "spanisch.spaet"
        public static let italienischSpaet = "italienisch.spaet"
        public static let russischSpaet = "russisch.spaet"
        public static let bildendeKunst = "bildende-kunst"
        public static let musik = "musik"
        public static let vkSprache = "vk-sprache"
        public static let literaturTheater = "literatur-theater"
        public static let geschichte = "geschichte"
        public static let geographie = "geographie"
        public static let gemeinschaftskunde = "gemeinschaftskunde"
        public static let wirtschaft = "wirtschaft"
        public static let religionEv = "religion.ev"
        public static let religionKath = "religion.kath"
        public static let ethik = "ethik"
        public static let philosophie = "philosophie"
        public static let psychologie = "psychologie"
        public static let mathematik = "mathematik"
        public static let physik = "physik"
        public static let chemie = "chemie"
        public static let biologie = "biologie"
        public static let nwt = "nwt"
        public static let informatik = "informatik"
        public static let vkMathematik = "vk-mathematik"
        public static let darstellendeGeometrie = "darstellende-geometrie"
        public static let astronomie = "astronomie"
        public static let geologie = "geologie"
        public static let sport = "sport"
        public static let seminarkurs = "seminarkurs"
    }
}
