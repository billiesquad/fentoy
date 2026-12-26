/********************************************************************************
** Form generated from reading UI file 'fentoy2diskwindow.ui'
**
** Created by: Qt User Interface Compiler version 5.9.0
**
** WARNING! All changes made in this file will be lost when recompiling UI file!
********************************************************************************/

#ifndef UI_FENTOY2DISKWINDOW_H
#define UI_FENTOY2DISKWINDOW_H

#include <QtCore/QVariant>
#include <QtWidgets/QAction>
#include <QtWidgets/QApplication>
#include <QtWidgets/QButtonGroup>
#include <QtWidgets/QComboBox>
#include <QtWidgets/QGroupBox>
#include <QtWidgets/QHeaderView>
#include <QtWidgets/QLabel>
#include <QtWidgets/QMainWindow>
#include <QtWidgets/QMenu>
#include <QtWidgets/QMenuBar>
#include <QtWidgets/QProgressBar>
#include <QtWidgets/QPushButton>
#include <QtWidgets/QWidget>

QT_BEGIN_NAMESPACE

class Ui_Fentoy2DiskWindow
{
public:
    QAction *actionSecure_Boot_Support;
    QAction *actionMBR;
    QAction *actionGPT;
    QAction *actionPartition_Configuration;
    QAction *actionClear_Fentoy;
    QAction *actionShow_All_Devices;
    QWidget *centralwidget;
    QGroupBox *groupBoxDevice;
    QComboBox *comboBoxDevice;
    QPushButton *ButtonRefresh;
    QGroupBox *groupBoxFentoyLocal;
    QLabel *labelFentoyLocalVer;
    QLabel *labelFentoyLocalPartStyle;
    QLabel *labelFentoyLocalSecure;
    QGroupBox *groupBoxFentoyDevice;
    QLabel *labelFentoyDeviceVer;
    QLabel *labelFentoyDevicePartStyle;
    QLabel *labelFentoyDeviceSecure;
    QGroupBox *groupBoxStatus;
    QProgressBar *progressBar;
    QPushButton *ButtonInstall;
    QPushButton *ButtonUpdate;
    QMenuBar *menubar;
    QMenu *menuOption;
    QMenu *menuPartition_Style;
    QMenu *menuLanguage;

    void setupUi(QMainWindow *Fentoy2DiskWindow)
    {
        if (Fentoy2DiskWindow->objectName().isEmpty())
            Fentoy2DiskWindow->setObjectName(QStringLiteral("Fentoy2DiskWindow"));
        Fentoy2DiskWindow->resize(441, 367);
        actionSecure_Boot_Support = new QAction(Fentoy2DiskWindow);
        actionSecure_Boot_Support->setObjectName(QStringLiteral("actionSecure_Boot_Support"));
        actionSecure_Boot_Support->setCheckable(true);
        actionMBR = new QAction(Fentoy2DiskWindow);
        actionMBR->setObjectName(QStringLiteral("actionMBR"));
        actionMBR->setCheckable(true);
        actionGPT = new QAction(Fentoy2DiskWindow);
        actionGPT->setObjectName(QStringLiteral("actionGPT"));
        actionGPT->setCheckable(true);
        actionPartition_Configuration = new QAction(Fentoy2DiskWindow);
        actionPartition_Configuration->setObjectName(QStringLiteral("actionPartition_Configuration"));
        actionClear_Fentoy = new QAction(Fentoy2DiskWindow);
        actionClear_Fentoy->setObjectName(QStringLiteral("actionClear_Fentoy"));
        actionShow_All_Devices = new QAction(Fentoy2DiskWindow);
        actionShow_All_Devices->setObjectName(QStringLiteral("actionShow_All_Devices"));
        actionShow_All_Devices->setCheckable(true);
        centralwidget = new QWidget(Fentoy2DiskWindow);
        centralwidget->setObjectName(QStringLiteral("centralwidget"));
        groupBoxDevice = new QGroupBox(centralwidget);
        groupBoxDevice->setObjectName(QStringLiteral("groupBoxDevice"));
        groupBoxDevice->setGeometry(QRect(10, 10, 421, 80));
        comboBoxDevice = new QComboBox(groupBoxDevice);
        comboBoxDevice->setObjectName(QStringLiteral("comboBoxDevice"));
        comboBoxDevice->setGeometry(QRect(10, 40, 361, 26));
        ButtonRefresh = new QPushButton(groupBoxDevice);
        ButtonRefresh->setObjectName(QStringLiteral("ButtonRefresh"));
        ButtonRefresh->setGeometry(QRect(380, 37, 30, 30));
        QIcon icon;
        icon.addFile(QStringLiteral("../refresh.ico"), QSize(), QIcon::Normal, QIcon::Off);
        ButtonRefresh->setIcon(icon);
        ButtonRefresh->setIconSize(QSize(24, 24));
        groupBoxFentoyLocal = new QGroupBox(centralwidget);
        groupBoxFentoyLocal->setObjectName(QStringLiteral("groupBoxFentoyLocal"));
        groupBoxFentoyLocal->setGeometry(QRect(10, 100, 205, 80));
        groupBoxFentoyLocal->setAlignment(Qt::AlignCenter);
        labelFentoyLocalVer = new QLabel(groupBoxFentoyLocal);
        labelFentoyLocalVer->setObjectName(QStringLiteral("labelFentoyLocalVer"));
        labelFentoyLocalVer->setGeometry(QRect(30, 30, 135, 41));
        labelFentoyLocalVer->setAlignment(Qt::AlignCenter);
        labelFentoyLocalPartStyle = new QLabel(groupBoxFentoyLocal);
        labelFentoyLocalPartStyle->setObjectName(QStringLiteral("labelFentoyLocalPartStyle"));
        labelFentoyLocalPartStyle->setGeometry(QRect(172, 60, 31, 18));
        labelFentoyLocalSecure = new QLabel(groupBoxFentoyLocal);
        labelFentoyLocalSecure->setObjectName(QStringLiteral("labelFentoyLocalSecure"));
        labelFentoyLocalSecure->setGeometry(QRect(12, 36, 21, 31));
        labelFentoyLocalSecure->setPixmap(QPixmap(QString::fromUtf8("../secure.ico")));
        groupBoxFentoyDevice = new QGroupBox(centralwidget);
        groupBoxFentoyDevice->setObjectName(QStringLiteral("groupBoxFentoyDevice"));
        groupBoxFentoyDevice->setGeometry(QRect(225, 100, 205, 80));
        groupBoxFentoyDevice->setAlignment(Qt::AlignCenter);
        labelFentoyDeviceVer = new QLabel(groupBoxFentoyDevice);
        labelFentoyDeviceVer->setObjectName(QStringLiteral("labelFentoyDeviceVer"));
        labelFentoyDeviceVer->setGeometry(QRect(30, 30, 135, 41));
        labelFentoyDeviceVer->setAlignment(Qt::AlignCenter);
        labelFentoyDevicePartStyle = new QLabel(groupBoxFentoyDevice);
        labelFentoyDevicePartStyle->setObjectName(QStringLiteral("labelFentoyDevicePartStyle"));
        labelFentoyDevicePartStyle->setGeometry(QRect(172, 60, 31, 18));
        labelFentoyDeviceSecure = new QLabel(groupBoxFentoyDevice);
        labelFentoyDeviceSecure->setObjectName(QStringLiteral("labelFentoyDeviceSecure"));
        labelFentoyDeviceSecure->setGeometry(QRect(12, 36, 21, 31));
        labelFentoyDeviceSecure->setPixmap(QPixmap(QString::fromUtf8("../secure.ico")));
        groupBoxStatus = new QGroupBox(centralwidget);
        groupBoxStatus->setObjectName(QStringLiteral("groupBoxStatus"));
        groupBoxStatus->setGeometry(QRect(10, 190, 421, 61));
        progressBar = new QProgressBar(groupBoxStatus);
        progressBar->setObjectName(QStringLiteral("progressBar"));
        progressBar->setGeometry(QRect(10, 30, 401, 23));
        progressBar->setValue(0);
        progressBar->setTextVisible(false);
        ButtonInstall = new QPushButton(centralwidget);
        ButtonInstall->setObjectName(QStringLiteral("ButtonInstall"));
        ButtonInstall->setGeometry(QRect(90, 275, 101, 41));
        ButtonUpdate = new QPushButton(centralwidget);
        ButtonUpdate->setObjectName(QStringLiteral("ButtonUpdate"));
        ButtonUpdate->setGeometry(QRect(250, 275, 101, 41));
        Fentoy2DiskWindow->setCentralWidget(centralwidget);
        menubar = new QMenuBar(Fentoy2DiskWindow);
        menubar->setObjectName(QStringLiteral("menubar"));
        menubar->setGeometry(QRect(0, 0, 441, 23));
        menuOption = new QMenu(menubar);
        menuOption->setObjectName(QStringLiteral("menuOption"));
        menuPartition_Style = new QMenu(menuOption);
        menuPartition_Style->setObjectName(QStringLiteral("menuPartition_Style"));
        menuLanguage = new QMenu(menubar);
        menuLanguage->setObjectName(QStringLiteral("menuLanguage"));
        Fentoy2DiskWindow->setMenuBar(menubar);

        menubar->addAction(menuOption->menuAction());
        menubar->addAction(menuLanguage->menuAction());
        menuOption->addAction(actionSecure_Boot_Support);
        menuOption->addAction(menuPartition_Style->menuAction());
        menuOption->addAction(actionPartition_Configuration);
        menuOption->addAction(actionClear_Fentoy);
        menuOption->addAction(actionShow_All_Devices);
        menuPartition_Style->addAction(actionMBR);
        menuPartition_Style->addAction(actionGPT);

        retranslateUi(Fentoy2DiskWindow);

        QMetaObject::connectSlotsByName(Fentoy2DiskWindow);
    } // setupUi

    void retranslateUi(QMainWindow *Fentoy2DiskWindow)
    {
        Fentoy2DiskWindow->setWindowTitle(QApplication::translate("Fentoy2DiskWindow", "Fentoy2Disk", Q_NULLPTR));
        actionSecure_Boot_Support->setText(QApplication::translate("Fentoy2DiskWindow", "Secure Boot Support", Q_NULLPTR));
        actionMBR->setText(QApplication::translate("Fentoy2DiskWindow", "MBR", Q_NULLPTR));
        actionGPT->setText(QApplication::translate("Fentoy2DiskWindow", "GPT", Q_NULLPTR));
        actionPartition_Configuration->setText(QApplication::translate("Fentoy2DiskWindow", "Partition Configuration", Q_NULLPTR));
        actionClear_Fentoy->setText(QApplication::translate("Fentoy2DiskWindow", "Clear Fentoy", Q_NULLPTR));
        actionShow_All_Devices->setText(QApplication::translate("Fentoy2DiskWindow", "Show All Devices", Q_NULLPTR));
        groupBoxDevice->setTitle(QApplication::translate("Fentoy2DiskWindow", "Device", Q_NULLPTR));
        ButtonRefresh->setText(QString());
        groupBoxFentoyLocal->setTitle(QApplication::translate("Fentoy2DiskWindow", "Fentoy In Package", Q_NULLPTR));
        labelFentoyLocalVer->setText(QApplication::translate("Fentoy2DiskWindow", "<html><head/><body><p><span style=\" font-size:20pt; font-weight:600; color:#ff0000;\">1.0.53</span></p></body></html>", Q_NULLPTR));
        labelFentoyLocalPartStyle->setText(QApplication::translate("Fentoy2DiskWindow", "<html><head/><body><p>MBR</p></body></html>", Q_NULLPTR));
        labelFentoyLocalSecure->setText(QString());
        groupBoxFentoyDevice->setTitle(QApplication::translate("Fentoy2DiskWindow", "Fentoy In Device", Q_NULLPTR));
        labelFentoyDeviceVer->setText(QApplication::translate("Fentoy2DiskWindow", "<html><head/><body><p><span style=\" font-size:20pt; font-weight:600; color:#ff0000;\">1.0.52</span></p></body></html>", Q_NULLPTR));
        labelFentoyDevicePartStyle->setText(QApplication::translate("Fentoy2DiskWindow", "<html><head/><body><p>GPT</p></body></html>", Q_NULLPTR));
        labelFentoyDeviceSecure->setText(QString());
        groupBoxStatus->setTitle(QApplication::translate("Fentoy2DiskWindow", "Status: REDAY", Q_NULLPTR));
        progressBar->setFormat(QString());
        ButtonInstall->setText(QApplication::translate("Fentoy2DiskWindow", "Install", Q_NULLPTR));
        ButtonUpdate->setText(QApplication::translate("Fentoy2DiskWindow", "Update", Q_NULLPTR));
        menuOption->setTitle(QApplication::translate("Fentoy2DiskWindow", "Option", Q_NULLPTR));
        menuPartition_Style->setTitle(QApplication::translate("Fentoy2DiskWindow", "Partition Style", Q_NULLPTR));
        menuLanguage->setTitle(QApplication::translate("Fentoy2DiskWindow", "Language", Q_NULLPTR));
    } // retranslateUi

};

namespace Ui {
    class Fentoy2DiskWindow: public Ui_Fentoy2DiskWindow {};
} // namespace Ui

QT_END_NAMESPACE

#endif // UI_FENTOY2DISKWINDOW_H
