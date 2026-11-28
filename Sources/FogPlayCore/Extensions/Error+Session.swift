import Foundation

extension Error {
    /// `true` — это **отмена** сетевой операции, а не ошибка сервера:
    /// POSIX ECANCELED (89) / URLError.cancelled (-999) / «Operation canceled».
    ///
    /// Зачем: система отменяет URLSession-задачи, когда приложение уходит
    /// в фон (на tvOS — по нажатию кнопки Menu/Home). Раньше порт показывал
    /// это как фатальную ошибку сессии («Error Domain=NSPOSIXErrorDomain
    /// Code=89 Operation canceled») и ронял трансляцию в меню. Android такой
    /// ошибки на экран не выводит — отмена не является сбоем протокола.
    public var isSessionCancellation: Bool {
        let nsError = self as NSError
        if nsError.domain == "NSPOSIXErrorDomain", nsError.code == 89 { return true }
        if nsError.domain == "NSURLErrorDomain", nsError.code == -999 { return true }
        let text = nsError.localizedDescription.lowercased()
        return text.contains("operation canceled") || text.contains("cancelled")
    }
}