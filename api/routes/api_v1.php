<?php

declare(strict_types=1);

use App\Domain\Identity\Enums\Permission;
use App\Http\Controllers\Api\V1\Account\DataExportController;
use App\Http\Controllers\Api\V1\Account\DeviceController;
use App\Http\Controllers\Api\V1\Account\NotificationController;
use App\Http\Controllers\Api\V1\Account\PhoneController;
use App\Http\Controllers\Api\V1\Account\ProfileController;
use App\Http\Controllers\Api\V1\Account\WishlistController;
use App\Http\Controllers\Api\V1\Admin\AuditLogController;
use App\Http\Controllers\Api\V1\Admin\BrandingController as AdminBrandingController;
use App\Http\Controllers\Api\V1\Admin\BundleController as AdminBundleController;
use App\Http\Controllers\Api\V1\Admin\CategoryController as AdminCategoryController;
use App\Http\Controllers\Api\V1\Admin\CouponController as AdminCouponController;
use App\Http\Controllers\Api\V1\Admin\CourseController as AdminCourseController;
use App\Http\Controllers\Api\V1\Admin\CourseVersionController;
use App\Http\Controllers\Api\V1\Admin\DashboardController;
use App\Http\Controllers\Api\V1\Admin\FeaturedCourseController;
use App\Http\Controllers\Api\V1\Admin\KycSubmissionController;
use App\Http\Controllers\Api\V1\Admin\LedgerAdjustmentController;
use App\Http\Controllers\Api\V1\Admin\LedgerController;
use App\Http\Controllers\Api\V1\Admin\LessonPreviewController;
use App\Http\Controllers\Api\V1\Admin\OrderController as AdminOrderController;
use App\Http\Controllers\Api\V1\Admin\PayoutBatchController;
use App\Http\Controllers\Api\V1\Admin\ProfessorApplicationController as AdminApplicationController;
use App\Http\Controllers\Api\V1\Admin\ProfessorController as AdminProfessorController;
use App\Http\Controllers\Api\V1\Admin\QaModerationController;
use App\Http\Controllers\Api\V1\Admin\RefundController as AdminRefundController;
use App\Http\Controllers\Api\V1\Admin\ReportController as AdminReportController;
use App\Http\Controllers\Api\V1\Admin\ReviewModerationController;
use App\Http\Controllers\Api\V1\Admin\SettingsController;
use App\Http\Controllers\Api\V1\Admin\StaffController;
use App\Http\Controllers\Api\V1\Admin\UserController as AdminUserController;
use App\Http\Controllers\Api\V1\Auth\ImpersonationController;
use App\Http\Controllers\Api\V1\Auth\LogoutController;
use App\Http\Controllers\Api\V1\Auth\OtpController;
use App\Http\Controllers\Api\V1\Auth\StaffPasswordController;
use App\Http\Controllers\Api\V1\Commerce\CheckoutController;
use App\Http\Controllers\Api\V1\Commerce\EnrollmentController;
use App\Http\Controllers\Api\V1\Commerce\GuestOrderController;
use App\Http\Controllers\Api\V1\Commerce\OrderController;
use App\Http\Controllers\Api\V1\Commerce\ReceiptController;
use App\Http\Controllers\Api\V1\Commerce\RefundController;
use App\Http\Controllers\Api\V1\Learning\CertificateController;
use App\Http\Controllers\Api\V1\Learning\LearningController;
use App\Http\Controllers\Api\V1\Learning\QuizAttemptController;
use App\Http\Controllers\Api\V1\Learning\ReviewController;
use App\Http\Controllers\Api\V1\Learning\ThreadController;
use App\Http\Controllers\Api\V1\Moderation\ReportController;
use App\Http\Controllers\Api\V1\Professor\AnalyticsController as ProfessorAnalyticsController;
use App\Http\Controllers\Api\V1\Professor\ApplicationController;
use App\Http\Controllers\Api\V1\Professor\AuthoringOptionsController;
use App\Http\Controllers\Api\V1\Professor\BundleController as StudioBundleController;
use App\Http\Controllers\Api\V1\Professor\CouponController as StudioCouponController;
use App\Http\Controllers\Api\V1\Professor\CourseController;
use App\Http\Controllers\Api\V1\Professor\DraftController;
use App\Http\Controllers\Api\V1\Professor\EarningsController;
use App\Http\Controllers\Api\V1\Professor\KycController;
use App\Http\Controllers\Api\V1\Professor\MediaController;
use App\Http\Controllers\Api\V1\Professor\PayoutMethodController;
use App\Http\Controllers\Api\V1\Professor\ReviewController as StudioReviewController;
use App\Http\Controllers\Api\V1\Professor\StudioProfileController;
use App\Http\Controllers\Api\V1\Professor\ThreadController as StudioThreadController;
use App\Http\Controllers\Api\V1\Protection\DocumentController;
use App\Http\Controllers\Api\V1\Protection\HlsController;
use App\Http\Controllers\Api\V1\Protection\PlaybackController;
use App\Http\Controllers\Api\V1\Public\BrandingController;
use App\Http\Controllers\Api\V1\Public\BundleController;
use App\Http\Controllers\Api\V1\Public\CategoryController;
use App\Http\Controllers\Api\V1\Public\ConfigController;
use App\Http\Controllers\Api\V1\Public\CourseController as PublicCourseController;
use App\Http\Controllers\Api\V1\Public\ProfessorController;
use App\Http\Controllers\Api\V1\Public\ProvinceController;
use App\Http\Controllers\Api\V1\Webhooks\FakeVideoUploadController;
use App\Http\Controllers\Api\V1\Webhooks\PaymentWebhookController;
use Illuminate\Support\Facades\Route;

/*
| Yekkola API v1 — prefix /api/v1 (see docs/architecture.md §4.2).
| Route groups by audience: auth, public, student, professor, admin, webhooks.
| Authorization is by policies + roles, never by client type.
*/

Route::get('/ping', fn () => ['status' => 'ok'])->name('ping');

// Public
Route::get('/provinces', [ProvinceController::class, 'index'])->name('provinces.index');

// Checkout (PRD-05)
Route::get('/checkout/rails', [CheckoutController::class, 'rails'])->name('checkout.rails');
// A parent with no account (PRD-05 FR-14): the order token stands in for sign-in
Route::post('/guest/orders', [GuestOrderController::class, 'store'])->middleware(['throttle:guest-orders', 'idempotent'])->name('guest.orders.store');
Route::get('/guest/orders/{order}', [GuestOrderController::class, 'show'])->middleware('throttle:order-status')->name('guest.orders.show');
Route::post('/guest/orders/{order}/payments', [GuestOrderController::class, 'pay'])->middleware(['throttle:payments', 'idempotent'])->name('guest.orders.pay');
Route::get('/guest/orders/{order}/receipt.pdf', [GuestOrderController::class, 'receipt'])->middleware('throttle:order-status')->name('guest.orders.receipt');
Route::get('/bundles', [BundleController::class, 'index'])->middleware('throttle:catalogue')->name('bundles.index');
Route::get('/bundles/{slug}', [BundleController::class, 'show'])->middleware('throttle:catalogue')->name('bundles.show');
Route::middleware('signed-in')->group(function () {
    Route::post('/courses/{course}/enroll', [EnrollmentController::class, 'store'])->name('courses.enroll');
    Route::post('/checkout/quote', [CheckoutController::class, 'quote'])->middleware('throttle:coupons')->name('checkout.quote');
    Route::post('/orders', [OrderController::class, 'store'])->middleware(['throttle:coupons', 'idempotent'])->name('orders.store');
    Route::get('/orders/{order}', [OrderController::class, 'show'])->middleware('throttle:order-status')->name('orders.show');
    Route::post('/orders/{order}/payments', [OrderController::class, 'pay'])->middleware(['throttle:payments', 'idempotent'])->name('orders.pay');
    Route::get('/me/orders', [OrderController::class, 'index'])->name('me.orders.index');
    Route::get('/orders/{order}/receipt', [ReceiptController::class, 'show'])->name('orders.receipt');
    Route::get('/orders/{order}/receipt.pdf', [ReceiptController::class, 'pdf'])->middleware('throttle:order-status')->name('orders.receipt.pdf');
    Route::post('/orders/{order}/refund-requests', [RefundController::class, 'store'])->name('orders.refund-requests.store');
    Route::get('/me/refunds', [RefundController::class, 'index'])->name('me.refunds.index');

    // Learning (PRD-06)
    Route::get('/me/enrollments', [LearningController::class, 'index'])->name('me.enrollments.index');
    Route::get('/me/courses/{course}', [LearningController::class, 'show'])->name('me.courses.show');
    Route::put('/me/progress', [LearningController::class, 'sync'])->middleware('throttle:progress')->name('me.progress.sync');
    Route::get('/lessons/{lesson}/quiz-attempts', [QuizAttemptController::class, 'index'])->name('lessons.quiz-attempts.index');
    Route::post('/lessons/{lesson}/quiz-attempts', [QuizAttemptController::class, 'store'])->middleware('throttle:quiz')->name('lessons.quiz-attempts.store');
    Route::put('/quiz-attempts/{attempt}', [QuizAttemptController::class, 'submit'])->middleware('throttle:quiz')->name('quiz-attempts.submit');
    // Content protection (PRD-07)
    Route::post('/lessons/{lesson}/playback', [PlaybackController::class, 'store'])->middleware('throttle:playback')->name('lessons.playback');
    Route::post('/lessons/{lesson}/playback/heartbeat', [PlaybackController::class, 'heartbeat'])->middleware('throttle:playback')->name('lessons.playback.heartbeat');
    Route::post('/lessons/{lesson}/offline-license', [PlaybackController::class, 'offline'])->middleware('throttle:playback')->name('lessons.offline-license');
    Route::get('/me/entitlements', [PlaybackController::class, 'entitlements'])->middleware('throttle:playback')->name('me.entitlements');
    Route::get('/lessons/{lesson}/document', [DocumentController::class, 'show'])->middleware('throttle:playback')->name('lessons.document');
    Route::get('/me/certificates', [CertificateController::class, 'index'])->name('me.certificates.index');
    Route::get('/me/certificates/{certificate}/pdf', [CertificateController::class, 'pdf'])->middleware('throttle:certificate-pdf')->name('me.certificates.pdf');
    Route::get('/courses/{course}/review', [ReviewController::class, 'show'])->name('courses.review.show');
    Route::post('/courses/{course}/review', [ReviewController::class, 'store'])->middleware('throttle:reviews')->name('courses.review.store');
    Route::patch('/courses/{course}/review', [ReviewController::class, 'update'])->middleware('throttle:reviews')->name('courses.review.update');
    Route::delete('/courses/{course}/review', [ReviewController::class, 'destroy'])->middleware('throttle:reviews')->name('courses.review.destroy');
    // Lesson Q&A (PRD-06 FR-13): enrolled students and the course's professor
    Route::get('/lessons/{lesson}/threads', [ThreadController::class, 'index'])->name('lessons.threads.index');
    Route::post('/lessons/{lesson}/threads', [ThreadController::class, 'store'])->middleware('throttle:qa')->name('lessons.threads.store');
    Route::get('/threads/{thread}', [ThreadController::class, 'show'])->name('threads.show');
    Route::post('/threads/{thread}/replies', [ThreadController::class, 'reply'])->middleware('throttle:qa')->name('threads.replies.store');
    // Reports (PRD-06 FR-14)
    Route::post('/reports', [ReportController::class, 'store'])->middleware('throttle:reports')->name('reports.store');
});

// Public catalogue (PRD-04)
Route::get('/categories', [CategoryController::class, 'index'])->name('categories.index');
Route::get('/branding', [BrandingController::class, 'show'])->name('branding.show');
Route::get('/config', [ConfigController::class, 'show'])->name('config.show');
Route::get('/courses', [PublicCourseController::class, 'index'])->middleware('throttle:catalogue')->name('courses.index');
Route::get('/courses/{slug}', [PublicCourseController::class, 'show'])->name('courses.show');
Route::get('/courses/{slug}/reviews', [ReviewController::class, 'index'])->middleware('throttle:catalogue')->name('courses.reviews.index');
Route::post('/lessons/{lesson}/preview-playback', [PlaybackController::class, 'preview'])->middleware('throttle:preview-playback')->name('lessons.preview-playback');
// Encrypted HLS (PRD-07 FR-02): playlists and the AES key, for enrolled students (with a live web stream) or previews.
Route::middleware('throttle:hls')->group(function (): void {
    Route::get('/lessons/{lesson}/hls/master.m3u8', [HlsController::class, 'master'])->name('lessons.hls.master');
    Route::get('/lessons/{lesson}/hls/key', [HlsController::class, 'key'])->name('lessons.hls.key');
    Route::get('/lessons/{lesson}/hls/{rendition}.m3u8', [HlsController::class, 'media'])->where('rendition', '[a-z0-9]{1,16}')->name('lessons.hls.media');
});
// Stamped documents behind short-lived signed links (PRD-07 FR-12)
Route::get('/documents/{stamp}/download', [DocumentController::class, 'download'])->middleware(['signed', 'throttle:playback'])->name('documents.download');
Route::get('/certificates/{serial}', [CertificateController::class, 'verify'])->middleware('throttle:certificates')->name('certificates.verify');
Route::get('/featured', [PublicCourseController::class, 'featured'])->name('featured');

// Auth (PRD-01)
Route::prefix('auth')->name('auth.')->group(function () {
    // Staff only: email + password into the back office (owner decision, 2026-10-31).
    Route::post('/staff/sign-in', [StaffPasswordController::class, 'signIn'])->middleware('throttle:staff-sign-in')->name('staff.sign-in');
    Route::post('/otp/request', [OtpController::class, 'request'])->name('otp.request');
    Route::post('/otp/verify', [OtpController::class, 'verify'])->middleware('throttle:otp-verify')->name('otp.verify');
    Route::post('/logout', LogoutController::class)->middleware('auth:sanctum')->name('logout');
});

// Account (any signed-in user)
Route::middleware('signed-in')->prefix('me')->name('me.')->group(function () {
    // Notifications (PRD-10 FR-03, FR-05)
    Route::get('/notifications', [NotificationController::class, 'index'])->name('notifications.index');
    Route::get('/notifications/unread-count', [NotificationController::class, 'unreadCount'])->name('notifications.unread-count');
    Route::post('/notifications/read', [NotificationController::class, 'markRead'])->name('notifications.read');
    Route::get('/notification-preferences', [NotificationController::class, 'preferences'])->name('notification-preferences.show');
    Route::put('/notification-preferences', [NotificationController::class, 'updatePreferences'])->name('notification-preferences.update');
    Route::get('/', [ProfileController::class, 'show'])->name('show');
    Route::put('/password', [StaffPasswordController::class, 'change'])->middleware('throttle:staff-sign-in')->name('password');
    Route::post('/impersonation/stop', [ImpersonationController::class, 'stop'])->name('impersonation.stop');
    Route::patch('/', [ProfileController::class, 'update'])->middleware('throttle:profile-update')->name('update');
    Route::delete('/', [ProfileController::class, 'destroy'])->middleware('throttle:account-deletion')->name('destroy');
    Route::delete('/deletion', [ProfileController::class, 'cancelDeletion'])->middleware('throttle:account-deletion')->name('deletion.cancel');

    Route::get('/devices', [DeviceController::class, 'index'])->name('devices.index');
    Route::put('/devices/current', [DeviceController::class, 'updateCurrent'])->middleware('throttle:profile-update')->name('devices.current.update');
    Route::delete('/devices/{device}', [DeviceController::class, 'destroy'])->name('devices.destroy');

    Route::post('/phone/otp', [PhoneController::class, 'requestOtp'])->middleware('throttle:otp-verify')->name('phone.otp');
    Route::put('/phone', [PhoneController::class, 'update'])->middleware('throttle:otp-verify')->name('phone.update');

    Route::post('/export', [DataExportController::class, 'store'])->name('export.store');
    Route::get('/export', [DataExportController::class, 'show'])->name('export.show');
    Route::get('/export/download', [DataExportController::class, 'download'])->middleware('throttle:exports')->name('export.download');

    Route::get('/wishlist', [WishlistController::class, 'index'])->name('wishlist.index');
    Route::post('/wishlist', [WishlistController::class, 'store'])->name('wishlist.store');
    Route::delete('/wishlist/{course}', [WishlistController::class, 'destroy'])->name('wishlist.destroy');
});

// Public professor pages (PRD-02 FR-12)
Route::get('/professors/{slug}', [ProfessorController::class, 'show'])->name('professors.show');

// Becoming a professor: any signed-in user (PRD-02 FR-01-03)
Route::middleware('signed-in')->prefix('professor/application')->name('professor.application.')->group(function () {
    Route::get('/', [ApplicationController::class, 'show'])->name('show');
    Route::put('/', [ApplicationController::class, 'save'])->name('save');
    Route::post('/submit', [ApplicationController::class, 'submit'])->name('submit');
    Route::post('/credentials', [ApplicationController::class, 'addCredential'])->middleware('throttle:uploads')->name('credentials.store');
    Route::delete('/credentials/{file}', [ApplicationController::class, 'removeCredential'])->name('credentials.destroy');
});

// Professor studio (PRD-02 FR-07-10)
Route::middleware(['signed-in', 'professor'])->prefix('professor')->name('professor.')->group(function () {
    // Coupons and bundles (PRD-05 FR-12, FR-13)
    Route::get('/coupons', [StudioCouponController::class, 'index'])->name('coupons.index');
    Route::post('/coupons', [StudioCouponController::class, 'store'])->name('coupons.store');
    Route::patch('/coupons/{coupon}', [StudioCouponController::class, 'update'])->name('coupons.update');
    Route::get('/bundles', [StudioBundleController::class, 'index'])->name('bundles.index');
    Route::post('/bundles', [StudioBundleController::class, 'store'])->name('bundles.store');
    Route::patch('/bundles/{bundle}', [StudioBundleController::class, 'update'])->name('bundles.update');

    Route::get('/profile', [StudioProfileController::class, 'show'])->name('profile.show');
    Route::patch('/profile', [StudioProfileController::class, 'update'])->name('profile.update');
    Route::post('/profile/avatar', [StudioProfileController::class, 'avatar'])->middleware('throttle:uploads')->name('profile.avatar');
    Route::post('/terms/accept', [StudioProfileController::class, 'acceptTerms'])->name('terms.accept');

    // Earnings (PRD-08 FR-09)
    Route::get('/earnings', [EarningsController::class, 'show'])->name('earnings.show');
    Route::get('/analytics/overview', [ProfessorAnalyticsController::class, 'overview'])->name('analytics.overview');
    Route::get('/analytics/courses/{course}', [ProfessorAnalyticsController::class, 'course'])->name('analytics.course');
    Route::get('/ledger', [EarningsController::class, 'statement'])->name('ledger.index');
    Route::get('/ledger.csv', [EarningsController::class, 'statementCsv'])->middleware('throttle:exports')->name('ledger.csv');
    Route::get('/payouts', [EarningsController::class, 'payouts'])->name('payouts.index');

    Route::get('/kyc', [KycController::class, 'show'])->name('kyc.show');
    Route::post('/kyc', [KycController::class, 'store'])->middleware('throttle:uploads')->name('kyc.store');

    // Reviews of my courses (PRD-06 FR-12)
    Route::get('/reviews', [StudioReviewController::class, 'index'])->name('reviews.index');
    Route::post('/reviews/{review}/reply', [StudioReviewController::class, 'reply'])->middleware('throttle:reviews')->name('reviews.reply');
    Route::get('/threads', [StudioThreadController::class, 'index'])->name('threads.index');

    // Courses (PRD-03)
    Route::get('/authoring-options', AuthoringOptionsController::class)->name('authoring-options');
    Route::get('/courses', [CourseController::class, 'index'])->name('courses.index');
    Route::post('/courses', [CourseController::class, 'store'])->name('courses.store');
    Route::get('/courses/{course}', [CourseController::class, 'show'])->name('courses.show');
    Route::patch('/courses/{course}', [CourseController::class, 'update'])->name('courses.update');
    Route::delete('/courses/{course}', [CourseController::class, 'destroy'])->name('courses.destroy');
    Route::post('/courses/{course}/draft', [CourseController::class, 'startDraft'])->name('courses.draft.start');
    Route::post('/courses/{course}/submit', [CourseController::class, 'submit'])->name('courses.submit');
    Route::post('/courses/{course}/withdraw', [CourseController::class, 'withdraw'])->name('courses.withdraw');
    Route::post('/courses/{course}/unpublish', [CourseController::class, 'unpublish'])->name('courses.unpublish');
    Route::post('/courses/{course}/republish', [CourseController::class, 'republish'])->name('courses.republish');
    Route::post('/courses/{course}/archive', [CourseController::class, 'archive'])->name('courses.archive');

    // Course builder: the draft version
    Route::get('/courses/{course}/draft', [DraftController::class, 'show'])->name('draft.show');
    Route::patch('/courses/{course}/draft', [DraftController::class, 'update'])->name('draft.update');
    Route::post('/courses/{course}/draft/cover', [DraftController::class, 'cover'])->middleware('throttle:uploads')->name('draft.cover');
    Route::put('/courses/{course}/draft/order', [DraftController::class, 'reorder'])->name('draft.reorder');
    Route::post('/courses/{course}/draft/sections', [DraftController::class, 'storeSection'])->name('draft.sections.store');
    Route::patch('/courses/{course}/draft/sections/{section}', [DraftController::class, 'updateSection'])->name('draft.sections.update');
    Route::delete('/courses/{course}/draft/sections/{section}', [DraftController::class, 'destroySection'])->name('draft.sections.destroy');
    Route::post('/courses/{course}/draft/lessons', [DraftController::class, 'storeLesson'])->name('draft.lessons.store');
    Route::patch('/courses/{course}/draft/lessons/{lesson}', [DraftController::class, 'updateLesson'])->name('draft.lessons.update');
    Route::delete('/courses/{course}/draft/lessons/{lesson}', [DraftController::class, 'destroyLesson'])->name('draft.lessons.destroy');
    Route::post('/courses/{course}/draft/lessons/{lesson}/media', [DraftController::class, 'mediaUpload'])->middleware('throttle:uploads')->name('draft.lessons.media');
    Route::post('/courses/{course}/draft/lessons/{lesson}/document', [DraftController::class, 'document'])->middleware('throttle:uploads')->name('draft.lessons.document');
    Route::put('/courses/{course}/draft/lessons/{lesson}/quiz', [DraftController::class, 'quiz'])->name('draft.lessons.quiz');
    Route::get('/media/{media}', [MediaController::class, 'show'])->name('media.show');
    Route::post('/media/{media}/parts', [MediaController::class, 'parts'])->middleware('throttle:upload-parts')->name('media.parts');
    Route::post('/media/{media}/complete', [MediaController::class, 'complete'])->middleware('throttle:upload-parts')->name('media.complete');

    Route::post('/payout-method/otp', [PayoutMethodController::class, 'requestOtp'])->middleware('throttle:otp-verify')->name('payout-method.otp');
    Route::put('/payout-method', [PayoutMethodController::class, 'update'])->middleware('throttle:otp-verify')->name('payout-method.update');
});

// Back office (PRD-09): staff only; each group checks a permission.
Route::middleware(['signed-in', 'staff', 'password-changed'])->prefix('admin')->name('admin.')->group(function () {
    Route::middleware('can:'.Permission::ModerationReview->value)->group(function () {
        Route::get('/professor-applications', [AdminApplicationController::class, 'index'])->name('professor-applications.index');
        Route::get('/professor-applications/{application}', [AdminApplicationController::class, 'show'])->name('professor-applications.show');
        Route::post('/professor-applications/{application}/start-review', [AdminApplicationController::class, 'startReview'])->name('professor-applications.start-review');
        Route::post('/professor-applications/{application}/approve', [AdminApplicationController::class, 'approve'])->name('professor-applications.approve');
        Route::post('/professor-applications/{application}/reject', [AdminApplicationController::class, 'reject'])->name('professor-applications.reject');
        Route::post('/professor-applications/{application}/request-info', [AdminApplicationController::class, 'requestInfo'])->name('professor-applications.request-info');
        Route::get('/professor-applications/{application}/credentials/{file}', [AdminApplicationController::class, 'credentialFile'])->middleware('throttle:sensitive-files')->name('professor-applications.credential');

        // Course review queue (PRD-09 FR-07)
        Route::get('/course-versions', [CourseVersionController::class, 'index'])->name('course-versions.index');
        Route::get('/course-versions/{version}', [CourseVersionController::class, 'show'])->name('course-versions.show');
        Route::post('/course-versions/{version}/approve', [CourseVersionController::class, 'approve'])->name('course-versions.approve');
        Route::post('/course-versions/{version}/reject', [CourseVersionController::class, 'reject'])->name('course-versions.reject');
        // Lesson preview in the review screen (PRD-09 FR-07): staff playlists, key and original documents.
        Route::middleware('throttle:hls')->group(function (): void {
            Route::get('/course-versions/{version}/lessons/{lesson}/preview', [LessonPreviewController::class, 'show'])->name('lesson-previews.show');
            Route::get('/course-versions/{version}/lessons/{lesson}/document', [LessonPreviewController::class, 'document'])->name('lesson-previews.document');
            Route::get('/media/{asset}/hls/master.m3u8', [LessonPreviewController::class, 'master'])->name('media-previews.master');
            Route::get('/media/{asset}/hls/key', [LessonPreviewController::class, 'key'])->name('media-previews.key');
            Route::get('/media/{asset}/hls/{rendition}.m3u8', [LessonPreviewController::class, 'media'])->where('rendition', '[a-z0-9]{1,16}')->name('media-previews.media');
        });
    });

    Route::middleware('can:'.Permission::KycView->value)->group(function () {
        Route::get('/kyc-submissions', [KycSubmissionController::class, 'index'])->name('kyc-submissions.index');
        Route::get('/kyc-submissions/{submission}', [KycSubmissionController::class, 'show'])->name('kyc-submissions.show');
        Route::get('/kyc-submissions/{submission}/files/{kind}', [KycSubmissionController::class, 'file'])->middleware('throttle:sensitive-files')->name('kyc-submissions.file');
    });

    Route::middleware(['can:'.Permission::KycView->value, 'can:'.Permission::KycReview->value])->group(function () {
        Route::post('/kyc-submissions/{submission}/verify', [KycSubmissionController::class, 'verify'])->name('kyc-submissions.verify');
        Route::post('/kyc-submissions/{submission}/reject', [KycSubmissionController::class, 'reject'])->name('kyc-submissions.reject');
    });

    Route::get('/courses', [AdminCourseController::class, 'index'])->middleware('can:'.Permission::CatalogView->value)->name('courses.index');

    Route::middleware('can:'.Permission::CatalogManage->value)->group(function () {
        Route::post('/courses/{course}/unpublish', [AdminCourseController::class, 'unpublish'])->name('courses.unpublish');
        Route::post('/courses/{course}/republish', [AdminCourseController::class, 'republish'])->name('courses.republish');
        Route::post('/courses/{course}/take-down', [AdminCourseController::class, 'takeDown'])->name('courses.take-down');
        Route::post('/courses/{course}/restore', [AdminCourseController::class, 'restore'])->name('courses.restore');
        Route::post('/courses/{course}/transfer', [AdminCourseController::class, 'transfer'])->name('courses.transfer');
        Route::get('/categories', [AdminCategoryController::class, 'index'])->name('categories.index');
        Route::post('/categories', [AdminCategoryController::class, 'store'])->name('categories.store');
        Route::put('/categories/order', [AdminCategoryController::class, 'order'])->name('categories.order');
        Route::patch('/categories/{category}', [AdminCategoryController::class, 'update'])->name('categories.update');
        Route::delete('/categories/{category}', [AdminCategoryController::class, 'destroy'])->name('categories.destroy');
        Route::get('/featured-courses', [FeaturedCourseController::class, 'index'])->name('featured-courses.index');
        Route::put('/featured-courses', [FeaturedCourseController::class, 'update'])->name('featured-courses.update');

    });

    // Refunds (PRD-09 FR-12)
    Route::middleware('can:'.Permission::FinanceRefunds->value)->group(function () {
        Route::get('/refunds', [AdminRefundController::class, 'index'])->name('refunds.index');
        Route::get('/refunds/{refund}', [AdminRefundController::class, 'show'])->name('refunds.show');
        Route::post('/refunds/{refund}/approve', [AdminRefundController::class, 'approve'])->name('refunds.approve');
        Route::post('/refunds/{refund}/reject', [AdminRefundController::class, 'reject'])->name('refunds.reject');
        Route::post('/refunds/{refund}/retry', [AdminRefundController::class, 'retry'])->name('refunds.retry');
        Route::post('/payments/{payment}/refund', [AdminRefundController::class, 'refundUnapplied'])->name('payments.refund');
    });

    // Professor payouts (PRD-08 FR-06–FR-08)
    Route::middleware('can:'.Permission::FinancePayouts->value)->group(function () {
        Route::get('/payout-batches', [PayoutBatchController::class, 'index'])->name('payout-batches.index');
        Route::post('/payout-batches', [PayoutBatchController::class, 'store'])->name('payout-batches.store');
        Route::get('/payout-batches/{batch}', [PayoutBatchController::class, 'show'])->name('payout-batches.show');
        Route::post('/payout-batches/{batch}/approve', [PayoutBatchController::class, 'approve'])->middleware('idempotent')->name('payout-batches.approve');
        Route::post('/payouts/{payout}/exclude', [PayoutBatchController::class, 'exclude'])->name('payouts.exclude');
    });

    // Platform settings (project-context "Platform settings")
    Route::middleware('can:'.Permission::SettingsManage->value)->group(function () {
        Route::get('/settings', [SettingsController::class, 'show'])->name('settings.show');
        Route::put('/settings', [SettingsController::class, 'update'])->name('settings.update');
        Route::post('/settings/branding/{asset}', [AdminBrandingController::class, 'update'])->name('settings.branding.update');
        Route::delete('/settings/branding/{asset}', [AdminBrandingController::class, 'destroy'])->name('settings.branding.destroy');
    });

    // Back-office home (PRD-09 FR-01): any staff member; blocks follow their permissions.
    Route::get('/dashboard', [DashboardController::class, 'show'])->name('dashboard.show');

    // Audit log (PRD-09 FR-16)
    Route::get('/audit-log', [AuditLogController::class, 'index'])->middleware('can:'.Permission::AuditView->value)->name('audit-log.index');

    // Staff (PRD-09 FR-17)
    Route::middleware('can:'.Permission::StaffManage->value)->group(function () {
        Route::get('/staff', [StaffController::class, 'index'])->name('staff.index');
        Route::get('/staff/permissions', [StaffController::class, 'permissions'])->name('staff.permissions');
        Route::post('/staff', [StaffController::class, 'store'])->middleware('throttle:staff-admin')->name('staff.store');
        Route::put('/staff/{user}', [StaffController::class, 'update'])->middleware('throttle:staff-admin')->name('staff.update');
        Route::delete('/staff/{user}', [StaffController::class, 'destroy'])->middleware('throttle:staff-admin')->name('staff.destroy');
        Route::put('/staff/{user}/password', [StaffPasswordController::class, 'setFor'])->middleware('throttle:staff-admin')->name('staff.password');
    });

    // Review moderation and reports (PRD-09 FR-10)
    Route::middleware('can:'.Permission::ModerationReports->value)->group(function () {
        Route::get('/reviews', [ReviewModerationController::class, 'index'])->name('reviews.index');
        Route::post('/reviews/{review}/hide', [ReviewModerationController::class, 'hide'])->name('reviews.hide');
        Route::post('/reviews/{review}/restore', [ReviewModerationController::class, 'restore'])->name('reviews.restore');
        Route::get('/threads', [QaModerationController::class, 'index'])->name('threads.index');
        Route::post('/threads/{thread}/hide', [QaModerationController::class, 'hideThread'])->name('threads.hide');
        Route::post('/threads/{thread}/restore', [QaModerationController::class, 'restoreThread'])->name('threads.restore');
        Route::post('/thread-replies/{reply}/hide', [QaModerationController::class, 'hideReply'])->name('thread-replies.hide');
        Route::post('/thread-replies/{reply}/restore', [QaModerationController::class, 'restoreReply'])->name('thread-replies.restore');
        Route::get('/reports', [AdminReportController::class, 'index'])->name('reports.index');
        Route::post('/reports/{report}/resolve', [AdminReportController::class, 'resolve'])->name('reports.resolve');
    });

    // Accounts (PRD-09 FR-04)
    Route::middleware('can:'.Permission::UsersView->value)->group(function () {
        Route::get('/users', [AdminUserController::class, 'index'])->name('users.index');
        Route::get('/users/{user}', [AdminUserController::class, 'show'])->name('users.show');
    });
    Route::middleware('can:'.Permission::UsersManage->value)->group(function () {
        Route::post('/users/{user}/status', [AdminUserController::class, 'status'])->name('users.status');
        Route::post('/users/{user}/sign-out', [AdminUserController::class, 'signOut'])->name('users.sign-out');
        Route::delete('/users/{user}/devices/{device}', [AdminUserController::class, 'removeDevice'])->name('users.devices.destroy');
        Route::post('/users/{user}/enrollments', [AdminUserController::class, 'grantEnrollment'])->name('users.enrollments.store');
        Route::post('/users/{user}/impersonate', [ImpersonationController::class, 'start'])->middleware('throttle:impersonation')->name('users.impersonate');
    });

    // Orders and payments (PRD-09 FR-11)
    Route::middleware('can:'.Permission::CommerceView->value)->group(function () {
        Route::get('/orders', [AdminOrderController::class, 'index'])->name('orders.index');
        Route::get('/orders/{order}', [AdminOrderController::class, 'show'])->name('orders.show');
        Route::post('/payments/{payment}/recheck', [AdminOrderController::class, 'recheck'])->middleware('throttle:payments')->name('payments.recheck');
    });

    // Ledger explorer (PRD-09 finance views)
    Route::middleware('can:'.Permission::FinanceView->value)->group(function () {
        Route::get('/ledger/accounts', [LedgerController::class, 'accounts'])->name('ledger.accounts.index');
        Route::get('/ledger/transactions', [LedgerController::class, 'transactions'])->name('ledger.transactions.index');
    });

    // Manual ledger adjustments (PRD-08 FR-11)
    Route::middleware('can:'.Permission::FinanceAdjustments->value)->group(function () {
        Route::post('/ledger/adjustments', [LedgerAdjustmentController::class, 'store'])->middleware('idempotent')->name('ledger.adjustments.store');
    });

    // Coupons and bundles (PRD-09 FR-13): a combinable permission, like finance
    Route::middleware('can:'.Permission::PromotionsManage->value)->group(function () {
        Route::get('/coupons', [AdminCouponController::class, 'index'])->name('coupons.index');
        Route::get('/coupons/options', [AdminCouponController::class, 'options'])->name('coupons.options');
        Route::post('/coupons', [AdminCouponController::class, 'store'])->name('coupons.store');
        Route::get('/coupons/{coupon}', [AdminCouponController::class, 'show'])->name('coupons.show');
        Route::patch('/coupons/{coupon}', [AdminCouponController::class, 'update'])->name('coupons.update');
        Route::get('/bundles', [AdminBundleController::class, 'index'])->name('bundles.index');
        Route::post('/bundles', [AdminBundleController::class, 'store'])->name('bundles.store');
        Route::patch('/bundles/{bundle}', [AdminBundleController::class, 'update'])->name('bundles.update');
    });

    Route::middleware('can:'.Permission::ProfessorsManage->value)->group(function () {
        Route::get('/professors', [AdminProfessorController::class, 'index'])->name('professors.index');
        Route::get('/professors/{professor}', [AdminProfessorController::class, 'show'])->name('professors.show');
        Route::patch('/professors/{professor}', [AdminProfessorController::class, 'update'])->name('professors.update');
        Route::post('/professors/{professor}/suspend', [AdminProfessorController::class, 'suspend'])->name('professors.suspend');
        Route::post('/professors/{professor}/reinstate', [AdminProfessorController::class, 'reinstate'])->name('professors.reinstate');
    });
});

// Webhooks: no auth; each provider verifies its signature.
Route::post('/webhooks/payments/{gateway}', PaymentWebhookController::class)->middleware('throttle:webhooks')->name('webhooks.payments');

// Fake video driver only (local, staging): stands in for R2's pre-signed part URLs.
Route::put('/_fake/video-uploads/{upload}/parts/{part}', FakeVideoUploadController::class)->whereNumber('part')->name('fake.video-upload');
