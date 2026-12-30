/** 突き合わせを、決まった時刻に始める */
public with sharing class KintoneReconcileDaily implements Schedulable {
    public void execute(SchedulableContext context) {
        System.enqueueJob(new KintoneReconcile());
    }
}
