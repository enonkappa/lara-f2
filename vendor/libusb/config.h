/* config.h for libusb built for iOS (arm64e). Based on libusb Xcode/config.h. */
#ifndef LIBUSB_IOS_CONFIG_H
#define LIBUSB_IOS_CONFIG_H

#define DEFAULT_VISIBILITY __attribute__ ((visibility ("default")))
#define ENABLE_LOGGING 1
#define HAVE_PTHREAD_THREADID_NP 1
#define HAVE_NFDS_T 1
#define HAVE_SYS_TIME_H 1
#define PLATFORM_POSIX 1
#define PRINTF_FORMAT(a, b) __attribute__ ((__format__ (__printf__, a, b)))
#define _GNU_SOURCE 1

#endif