import XCTest
@testable import Voya

final class LocalizationTests: XCTestCase {
    private let missing = "__missing__"

    private func bundle(for language: AppLanguage) throws -> Bundle {
        let path = try XCTUnwrap(Bundle.main.path(forResource: language.rawValue, ofType: "lproj"), "Missing \(language.rawValue).lproj")
        return try XCTUnwrap(Bundle(path: path))
    }

    func testEveryKeyIsTranslatedInEveryLanguage() throws {
        for language in AppLanguage.allCases {
            let bundle = try bundle(for: language)
            for key in L10n.allCases {
                let value = bundle.localizedString(forKey: key.rawValue, value: missing, table: nil)
                XCTAssertNotEqual(value, missing, "\(key.rawValue) missing in \(language.rawValue)")
                XCTAssertFalse(value.trimmingCharacters(in: .whitespaces).isEmpty, "\(key.rawValue) empty in \(language.rawValue)")
                XCTAssertNotEqual(value, key.rawValue, "\(key.rawValue) untranslated in \(language.rawValue)")
            }
        }
    }

    func testKnownTranslations() throws {
        let portuguese = try bundle(for: .portugueseBrazil)
        let english = try bundle(for: .english)
        let spanish = try bundle(for: .spanish)
        XCTAssertEqual(L10n.rideStartTrip.localized(in: portuguese), "Iniciar corrida")
        XCTAssertEqual(L10n.rideStartTrip.localized(in: english), "Start ride")
        XCTAssertEqual(L10n.rideStartTrip.localized(in: spanish), "Iniciar viaje")
        XCTAssertEqual(L10n.rideReportProblem.localized(in: portuguese), "Reportar problema")
        XCTAssertEqual(L10n.rideReportProblem.localized(in: english), "Report a problem")
        XCTAssertEqual(L10n.rideSpeed.localized(in: english), "Speed")
        XCTAssertEqual(L10n.rideCancelKeep.localized(in: portuguese), "Manter corrida")
        XCTAssertEqual(L10n.rideCancelAnyway.localized(in: portuguese), "Cancelar mesmo assim")
        XCTAssertEqual(L10n.rideCancelAnyway.localized(in: english), "Cancel anyway")
        XCTAssertEqual(L10n.rideCancelAnyway.localized(in: spanish), "Cancelar de todos modos")
        XCTAssertTrue(L10n.rideCancelConfirmMessage.localized(in: portuguese).contains("%@"))
        XCTAssertEqual(L10n.historyStatusCanceled.localized(in: portuguese), "Cancelada")
        XCTAssertEqual(L10n.rideChooseCategory.localized(in: portuguese), "Sua Voya")
        XCTAssertEqual(L10n.paymentTitle.localized(in: english), "Payment methods")
        XCTAssertEqual(L10n.paymentVoyaCardName.localized(in: spanish), "Tarjeta Voya")
        XCTAssertEqual(L10n.paymentAcceptedNote.localized(in: portuguese), "Apenas cartões de crédito e o cartão Voya.")
        XCTAssertEqual(L10n.feedbackQuestion.localized(in: portuguese), "Sua corrida ocorreu como esperava?")
        XCTAssertEqual(L10n.feedbackYes.localized(in: english), "Yes")
        XCTAssertEqual(L10n.feedbackQuestion.localized(in: spanish), "¿Tu viaje salió como esperabas?")
        XCTAssertEqual(L10n.centerScan.localized(in: portuguese), "Escanear código QR")
        XCTAssertEqual(L10n.rideVoyaCenter.localized(in: portuguese), "Voya Center")
        XCTAssertEqual(L10n.settingsAbout.localized(in: portuguese), "Sobre este app")
        XCTAssertEqual(L10n.aboutCreatedBy.localized(in: portuguese), "Projeto criado por **Leonardo da Costa Aguiar**")
        XCTAssertEqual(L10n.settingsNoTrips.localized(in: portuguese), "Você ainda não fez corridas neste mês.")
        XCTAssertEqual(L10n.categoryComfortSubtitle.localized(in: portuguese), "O Comfort é o serviço padrão, pensado para quem busca praticidade.")
        XCTAssertEqual(L10n.categoryAuroraSubtitle.localized(in: portuguese), "Aurora é a opção premium, com recursos ampliados e uma experiência ainda mais completa.")
        XCTAssertEqual(L10n.paymentVoyaBenefit.localized(in: portuguese), "Acumule pontos para trocar por produtos e experiências.")
        XCTAssertEqual(L10n.settingsHaptics.localized(in: portuguese), "Vibração")
        XCTAssertEqual(L10n.rewardsSectionElectronics.localized(in: portuguese), "Eletrônicos")
        XCTAssertEqual(L10n.rewardsSectionPerfume.localized(in: portuguese), "Perfumaria")
        XCTAssertEqual(L10n.rewardsSectionCoupons.localized(in: portuguese), "Cupons de serviços")
        XCTAssertEqual(L10n.emergencyQuestion.localized(in: portuguese), "O que está acontecendo?")
        XCTAssertEqual(L10n.activityRescue.localized(in: portuguese), "Carro de suporte a caminho")
        XCTAssertEqual(L10n.activityRescue.localized(in: english), "Support car on the way")
        XCTAssertEqual(L10n.activityRescue.localized(in: spanish), "Auto de asistencia en camino")
        XCTAssertNil(L10n(rawValue: "emergency.end_trip"))
        XCTAssertEqual(L10n.emergencyRescueVehicle.localized(in: portuguese), "Veículo de suporte")
        XCTAssertEqual(L10n.emergencyStoppingTitle.localized(in: english), "Stopping safely")
        XCTAssertEqual(L10n.problemDoorNotUnlocked.localized(in: portuguese), "Porta não destravou")
        XCTAssertEqual(L10n.problemCategorySafety.localized(in: portuguese), "Comportamento do veículo e segurança")
        XCTAssertEqual(L10n.routeChangeKeep.localized(in: portuguese), "Manter rota")
        XCTAssertEqual(L10n.historySwipeDelete.localized(in: portuguese), "Excluir")
        XCTAssertEqual(L10n.rideTimeToDestination.localized(in: portuguese), "Tempo até o destino")
        XCTAssertEqual(L10n.summarySaved.localized(in: portuguese), "Total economizado")
        XCTAssertEqual(L10n.summarySaved.localized(in: english), "Total saved")
        XCTAssertEqual(L10n.tabSettings.localized(in: portuguese), "Configurações")
        XCTAssertEqual(L10n.settingsAppearanceSystem.localized(in: portuguese), "Automático")
        XCTAssertEqual(L10n.settingsAppearanceDark.localized(in: english), "Dark")
        XCTAssertEqual(L10n.settingsUnitsImperial.localized(in: spanish), "Imperial")
        XCTAssertEqual(L10n.settingsReports.localized(in: portuguese), "Relatórios de uso")
        for key in [L10n.paymentPointsBalance, .paymentPointsEarned, .centerMusicSynced, .rewardsMissing] {
            for bundle in [portuguese, english, spanish] {
                XCTAssertTrue(key.localized(in: bundle).contains("%@"), key.rawValue)
            }
        }
        XCTAssertEqual(L10n.supportInsuranceNote.localized(in: portuguese), "Sem custo extra — o suporte faz parte do Seguro Voya.")
        XCTAssertEqual(L10n.supportInsuranceNote.localized(in: english), "No extra cost — support is part of Seguro Voya.")
        XCTAssertEqual(L10n.supportInsuranceNote.localized(in: spanish), "Sin costo extra — el soporte forma parte del Seguro Voya.")
        XCTAssertEqual(L10n.rideArrivalTime.localized(in: portuguese), "Chegada estimada")
        XCTAssertEqual(L10n.rideEmergencyStop.localized(in: english), "Emergency stop")
        XCTAssertEqual(L10n.rideChangeRoute.localized(in: spanish), "Cambiar ruta")
    }

    func testRawValuesAreUnique() {
        let keys = L10n.allCases.map(\.rawValue)
        XCTAssertEqual(keys.count, Set(keys).count)
    }

    func testKeyCountMatchesCatalog() {
        XCTAssertEqual(L10n.allCases.count, 254)
    }

    func testNewVoiceToneKeys() throws {
        let portuguese = try bundle(for: .portugueseBrazil)
        let english = try bundle(for: .english)
        let spanish = try bundle(for: .spanish)
        XCTAssertEqual(L10n.feedbackSkip.localized(in: portuguese), "Pular avaliação")
        XCTAssertEqual(L10n.feedbackSkip.localized(in: english), "Skip rating")
        XCTAssertEqual(L10n.feedbackSkip.localized(in: spanish), "Omitir valoración")
        XCTAssertEqual(L10n.activityProgress.localized(in: portuguese), "Progresso da corrida")
        XCTAssertEqual(L10n.activityProgress.localized(in: english), "Ride progress")
        XCTAssertEqual(L10n.activityProgress.localized(in: spanish), "Progreso del viaje")
        XCTAssertEqual(L10n.qrScanAgain.localized(in: portuguese), "Escanear novamente")
        XCTAssertEqual(L10n.qrScanAgain.localized(in: english), "Scan again")
        XCTAssertEqual(L10n.qrScanAgain.localized(in: spanish), "Escanear de nuevo")
        XCTAssertEqual(L10n.qrPreparing.localized(in: portuguese), "Preparando câmera…")
        XCTAssertEqual(L10n.qrPreparing.localized(in: english), "Preparing camera…")
        XCTAssertEqual(L10n.qrPreparing.localized(in: spanish), "Preparando la cámara…")
        XCTAssertEqual(L10n.centerTempMinReached.localized(in: portuguese), "Temperatura mínima atingida")
        XCTAssertEqual(L10n.centerTempMinReached.localized(in: english), "Minimum temperature reached")
        XCTAssertEqual(L10n.centerTempMinReached.localized(in: spanish), "Temperatura mínima alcanzada")
        XCTAssertEqual(L10n.centerTempMaxReached.localized(in: portuguese), "Temperatura máxima atingida")
        XCTAssertEqual(L10n.centerTempMaxReached.localized(in: english), "Maximum temperature reached")
        XCTAssertEqual(L10n.centerTempMaxReached.localized(in: spanish), "Temperatura máxima alcanzada")
        XCTAssertEqual(L10n.errorRetry.localized(in: portuguese), "Tentar novamente")
        XCTAssertEqual(L10n.errorRetry.localized(in: english), "Try again")
        XCTAssertEqual(L10n.errorRetry.localized(in: spanish), "Intentar de nuevo")
        XCTAssertEqual(L10n.loadingTitle.localized(in: portuguese), "Carregando")
        XCTAssertEqual(L10n.loadingTitle.localized(in: english), "Loading")
        XCTAssertEqual(L10n.loadingTitle.localized(in: spanish), "Cargando")
        XCTAssertEqual(L10n.quoteLoading.localized(in: portuguese), "Calculando o preço da corrida")
        XCTAssertEqual(L10n.quoteLoading.localized(in: english), "Calculating your ride price")
        XCTAssertEqual(L10n.quoteLoading.localized(in: spanish), "Calculando el precio del viaje")
        XCTAssertEqual(L10n.emergencySupportCar.localized(in: portuguese), "Carro de suporte")
        XCTAssertEqual(L10n.emergencySupportCar.localized(in: english), "Support car")
        XCTAssertEqual(L10n.emergencySupportCar.localized(in: spanish), "Auto de asistencia")
        XCTAssertEqual(L10n.arrivalAlertMorning.localized(in: portuguese), "Estamos chegando ao destino. Por gentileza, verifique seus pertences. A Voya agradece sua preferência! Tenha um bom dia!")
        XCTAssertEqual(L10n.arrivalAlertAfternoon.localized(in: portuguese), "Estamos chegando ao destino. Por gentileza, verifique seus pertences. A Voya agradece sua preferência! Tenha uma boa tarde!")
        XCTAssertEqual(L10n.arrivalAlertNight.localized(in: portuguese), "Estamos chegando ao destino. Por gentileza, verifique seus pertences. A Voya agradece sua preferência! Tenha uma boa noite!")
        XCTAssertEqual(L10n.arrivalAlertMorning.localized(in: english), "We are arriving at your destination. Please check your belongings. Voya thanks you for riding with us! Have a good morning!")
        XCTAssertEqual(L10n.arrivalAlertAfternoon.localized(in: english), "We are arriving at your destination. Please check your belongings. Voya thanks you for riding with us! Have a good afternoon!")
        XCTAssertEqual(L10n.arrivalAlertNight.localized(in: english), "We are arriving at your destination. Please check your belongings. Voya thanks you for riding with us! Have a good evening!")
        XCTAssertEqual(L10n.arrivalAlertMorning.localized(in: spanish), "Estamos llegando a tu destino. Por favor, revisa tus pertenencias. ¡Voya agradece tu preferencia! ¡Que tengas un buen día!")
        XCTAssertEqual(L10n.arrivalAlertAfternoon.localized(in: spanish), "Estamos llegando a tu destino. Por favor, revisa tus pertenencias. ¡Voya agradece tu preferencia! ¡Que tengas una buena tarde!")
        XCTAssertEqual(L10n.arrivalAlertNight.localized(in: spanish), "Estamos llegando a tu destino. Por favor, revisa tus pertenencias. ¡Voya agradece tu preferencia! ¡Que tengas una buena noche!")
        XCTAssertEqual(L10n.arrivalAlertTitle.localized(in: portuguese), "Quase lá!")
        XCTAssertEqual(L10n.arrivalAlertTitle.localized(in: english), "Almost there!")
        XCTAssertEqual(L10n.arrivalAlertTitle.localized(in: spanish), "¡Ya casi llegas!")
    }

    func testLanguageResolution() {
        XCTAssertEqual(AppLanguage.resolve(preferred: ["pt-BR"]), .portugueseBrazil)
        XCTAssertEqual(AppLanguage.resolve(preferred: ["pt-PT"]), .portugueseBrazil)
        XCTAssertEqual(AppLanguage.resolve(preferred: ["en-US"]), .english)
        XCTAssertEqual(AppLanguage.resolve(preferred: ["es-MX"]), .spanish)
        XCTAssertEqual(AppLanguage.resolve(preferred: ["fr", "es"]), .spanish)
        XCTAssertEqual(AppLanguage.resolve(preferred: []), .portugueseBrazil)
    }

    func testLanguageCodesAndLocales() {
        XCTAssertEqual(AppLanguage.portugueseBrazil.code, "pt-BR")
        XCTAssertEqual(AppLanguage.english.code, "en")
        XCTAssertEqual(AppLanguage.spanish.code, "es")
        XCTAssertEqual(AppLanguage.portugueseBrazil.locale.identifier, "pt_BR")
    }

    func testTripStatusTitles() {
        XCTAssertEqual(TripStatus.completed.title, .historyStatusCompleted)
        XCTAssertEqual(TripStatus.emergencyStopped.title, .historyStatusEmergency)
    }

    func testPointsTextUsesSingularForOnePoint() {
        XCTAssertEqual(PointsText.key(count: 1, singular: .paymentPointsBalanceSingular, plural: .paymentPointsBalance), .paymentPointsBalanceSingular)
        XCTAssertEqual(PointsText.key(count: 1, singular: .paymentPointsEarnedSingular, plural: .paymentPointsEarned), .paymentPointsEarnedSingular)
        XCTAssertEqual(PointsText.key(count: 1, singular: .rewardsMissingSingular, plural: .rewardsMissing), .rewardsMissingSingular)
    }

    func testPointsTextUsesPluralForZeroAndManyPoints() {
        XCTAssertEqual(PointsText.key(count: 0, singular: .rewardsMissingSingular, plural: .rewardsMissing), .rewardsMissing)
        XCTAssertEqual(PointsText.key(count: 2, singular: .rewardsMissingSingular, plural: .rewardsMissing), .rewardsMissing)
    }
}
